const { onRequest } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const express = require("express");
const cors = require("cors");
const crypto = require("node:crypto");
const { Chess } = require("chess.js");
admin.initializeApp();
const db = admin.firestore(), FV = admin.firestore.FieldValue;
const app = express();
app.use(cors({origin:true,methods:["GET","POST","PUT","DELETE","OPTIONS"],allowedHeaders:["Authorization","Content-Type"]}));
app.use(express.json({limit:"32kb"}));
const user = id => db.collection("users").doc(id);
const wallet = id => db.collection("wallets").doc(id);
const friendship = (a,b) => [a,b].sort().join("__");
const inbox = id => user(id).collection("notifications");
const display = d => d.displayName || (d.email ? d.email.split("@")[0] : "Learny member");
const fail = (r,c,e) => r.status(c).json({error:e});
async function push(uid,actor,kind,title,body,payload={}) {
 const a=actor?await user(actor).get():null;
 await inbox(uid).add({kind,title,body,payload,actorId:actor||null,actorName:a&&a.exists?display(a.data()):"Learny",createdAt:FV.serverTimestamp(),readAt:null});
 const devices=await user(uid).collection("devices").get(),tokens=devices.docs.map(d=>d.get("token")).filter(Boolean);
 if(!tokens.length)return;
 try {
  const result=await admin.messaging().sendEachForMulticast({tokens,notification:{title,body},data:Object.fromEntries(Object.entries(payload).map(([k,v])=>[k,String(v)]))});
  const stale=devices.docs.filter((d,i)=>result.responses[i].error&&["messaging/invalid-registration-token","messaging/registration-token-not-registered"].includes(result.responses[i].error.code));
  if(stale.length)await db.runTransaction(async tx=>stale.forEach(d=>tx.delete(d.ref)));
 } catch(e){console.error("FCM error",e.message);}
}
async function authenticate(q,r,next){
 const h=q.headers.authorization||"";
 if(!h.startsWith("Bearer "))return fail(r,401,"Firebase ID token required");
 try{q.user=await admin.auth().verifyIdToken(h.slice(7),true);next();}
 catch(_){return fail(r,401,"Invalid or expired Firebase ID token");}
}
app.get("/health",(_q,r)=>r.json({status:"ok",backend:"firebase"}));
app.use(authenticate);
app.get("/me",async(q,r)=>{const s=await user(q.user.uid).get();r.json({id:q.user.uid,name:s.exists?display(s.data()):display(q.user),email:q.user.email||""});});
app.get("/profile",async(q,r)=>{
 const [s,f1,f2,a,b]=await Promise.all([user(q.user.uid).get(),db.collection("follows").where("followedId","==",q.user.uid).count().get(),db.collection("follows").where("followerId","==",q.user.uid).count().get(),db.collection("friendships").where("userA","==",q.user.uid).count().get(),db.collection("friendships").where("userB","==",q.user.uid).count().get()]);
 const d=s.exists?s.data():{};
 r.json({id:q.user.uid,name:d.displayName||display(q.user),email:q.user.email||d.email||"",avatar_url:d.avatarUrl||null,course_ids:d.courseIds||[],followers_count:f1.data().count,following_count:f2.data().count,friends_count:a.data().count+b.data().count});
});
app.put("/profile",async(q,r)=>{
 const b=q.body||{},p={email:q.user.email||"",nameLower:(typeof b.name==="string"?b.name:display(q.user)).toLowerCase(),updatedAt:FV.serverTimestamp()};
 if(typeof b.name==="string"&&b.name.trim())p.displayName=b.name.trim().slice(0,80);
 if(typeof b.avatarUrl==="string"||b.avatarUrl===null)p.avatarUrl=b.avatarUrl;
 if(Array.isArray(b.courseIds))p.courseIds=b.courseIds.filter(x=>typeof x==="string").slice(0,40);
 await user(q.user.uid).set(p,{merge:true});
 r.json({id:q.user.uid,name:p.displayName||display(q.user),avatar_url:p.avatarUrl||null,course_ids:p.courseIds||[]});
});
app.get("/progress",async(q,r)=>{
 const s=await user(q.user.uid).collection("completedLessons").orderBy("completedAt","desc").limit(5000).get();
 const lessons=s.docs.map(d=>({lesson_id:d.get("lessonId")||d.id,completed_at:d.get("completedAt")?.toDate?.().toISOString?.()||new Date().toISOString(),xp:d.get("xp")||25}));
 r.json({lessons,totalXP:lessons.reduce((n,x)=>n+x.xp,0)});
});
app.post("/progress/complete",async(q,r)=>{
 const id=typeof q.body.lessonId==="string"?q.body.lessonId.trim().slice(0,160):"";if(!id)return fail(r,400,"lessonId is required");
 const lesson=user(q.user.uid).collection("completedLessons").doc(encodeURIComponent(id)),w=wallet(q.user.uid),day=new Date().toISOString().slice(0,10);let created=false,balance=0;
 await db.runTransaction(async tx=>{const [old,ws]=await Promise.all([tx.get(lesson),tx.get(w)]);balance=ws.exists?(ws.get("balance")||0):0;if(!old.exists){created=true;balance+=10;tx.set(lesson,{lessonId:id,completedAt:FV.serverTimestamp(),xp:25});tx.set(w,{balance,updatedAt:FV.serverTimestamp()},{merge:true});tx.set(user(q.user.uid).collection("dailyActivity").doc(day),{date:day,xpEarned:FV.increment(25),updatedAt:FV.serverTimestamp()},{merge:true});}});
 r.status(created?201:200).json({completed:created,lesson:created?{lesson_id:id,completed_at:new Date().toISOString(),xp:25}:null,walletBalance:balance});
});
app.get("/videos/favorites",async(q,r)=>{const s=await user(q.user.uid).collection("savedVideos").orderBy("savedAt","desc").get();r.json(s.docs.map(d=>({video_id:d.get("videoId"),saved_at:d.get("savedAt")?.toDate?.().toISOString?.()||null})));});
app.put("/videos/favorites/:id",async(q,r)=>{await user(q.user.uid).collection("savedVideos").doc(encodeURIComponent(q.params.id)).set({videoId:q.params.id,savedAt:FV.serverTimestamp()},{merge:true});r.status(204).end();});
app.delete("/videos/favorites/:id",async(q,r)=>{await user(q.user.uid).collection("savedVideos").doc(encodeURIComponent(q.params.id)).delete();r.status(204).end();});
app.get("/wallet",async(q,r)=>{const ref=wallet(q.user.uid);await ref.set({balance:0},{merge:true});const s=await ref.get();r.json({balance:s.get("balance")||0});});
app.post("/wallet/spend",async(q,r)=>{
 const costs={energy_refill:20,double_xp:50,streak_restore:100},purpose=q.body.purpose;if(!Object.hasOwn(costs,purpose))return fail(r,400,"Invalid purchase");
 const ref=wallet(q.user.uid);let balance=0,ok=false;await db.runTransaction(async tx=>{const s=await tx.get(ref),n=s.exists?(s.get("balance")||0):0;ok=n>=costs[purpose];balance=ok?n-costs[purpose]:n;if(ok)tx.set(ref,{balance,updatedAt:FV.serverTimestamp()},{merge:true});});
 if(!ok)return fail(r,400,"Not enough jewels");r.json({balance,purpose,cost:costs[purpose]});
});
app.post("/wallet/gift",async(q,r)=>{
 const id=q.body.friendId,n=Number(q.body.amount);if(typeof id!=="string"||id===q.user.uid||!Number.isInteger(n)||n<1||n>1000)return fail(r,400,"Invalid gift");
 const f=db.collection("friendships").doc(friendship(q.user.uid,id)),a=wallet(q.user.uid),b=wallet(id);let ok=false,senderBalance=0,recipientBalance=0;
 await db.runTransaction(async tx=>{const [fs,as,bs]=await Promise.all([tx.get(f),tx.get(a),tx.get(b)]);if(!fs.exists)return;const av=as.exists?(as.get("balance")||0):0;if(av<n)return;ok=true;senderBalance=av-n;recipientBalance=(bs.exists?(bs.get("balance")||0):0)+n;tx.set(a,{balance:senderBalance,updatedAt:FV.serverTimestamp()},{merge:true});tx.set(b,{balance:recipientBalance,updatedAt:FV.serverTimestamp()},{merge:true});tx.set(db.collection("jewelTransfers").doc(),{senderId:q.user.uid,recipientId:id,amount:n,createdAt:FV.serverTimestamp()});});
 if(!ok)return fail(r,400,"Not enough jewels or not an accepted friend");await push(id,q.user.uid,"jewel_gift","You received jewels","A friend sent you "+n+" jewels",{amount:n});r.json({sent:n,senderBalance,recipientBalance});
});
app.get("/friends",async(q,r)=>{
 const [a,b]=await Promise.all([db.collection("friendships").where("userA","==",q.user.uid).get(),db.collection("friendships").where("userB","==",q.user.uid).get()]);
 const ids=[...a.docs.map(d=>d.get("userB")),...b.docs.map(d=>d.get("userA"))],friends=await Promise.all(ids.map(async id=>{const s=await user(id).get();return{id,name:s.exists?display(s.data()):"Learny member",email:s.exists?(s.get("email")||""):""};}));r.json({friends});
});
app.get("/friends/requests",async(q,r)=>{
 const s=await db.collection("friendRequests").where("recipientId","==",q.user.uid).where("status","==","pending").orderBy("createdAt","desc").get(),requests=await Promise.all(s.docs.map(async d=>{const u=await user(d.get("senderId")).get();return{id:d.id,sender_id:d.get("senderId"),name:u.exists?display(u.data()):"Learny member",email:u.exists?(u.get("email")||""):""};}));r.json({requests});
});
app.post("/friends/request",async(q,r)=>{
 const email=typeof q.body.email==="string"?q.body.email.trim().toLowerCase():"",targetId=typeof q.body.userId==="string"?q.body.userId:"",target=targetId?await admin.auth().getUser(targetId).catch(()=>null):email?await admin.auth().getUserByEmail(email).catch(()=>null):null;
 if(!target)return fail(r,404,"No account found");if(target.uid===q.user.uid)return fail(r,400,"You cannot add yourself");
 const id=q.user.uid+"__"+target.uid;await db.collection("friendRequests").doc(id).set({senderId:q.user.uid,recipientId:target.uid,status:"pending",createdAt:FV.serverTimestamp(),updatedAt:FV.serverTimestamp()},{merge:true});
 await push(target.uid,q.user.uid,"friend_request","Friend request","sent you a friend request",{requestId:id});r.status(201).json({id,status:"pending"});
});
app.post("/friends/requests/:id/accept",async(q,r)=>{
 const ref=db.collection("friendRequests").doc(q.params.id);let sender="",ok=false;
 await db.runTransaction(async tx=>{const s=await tx.get(ref);if(!s.exists||s.get("recipientId")!==q.user.uid||s.get("status")!=="pending")return;sender=s.get("senderId");const [a,b]=[q.user.uid,sender].sort();tx.set(db.collection("friendships").doc(friendship(a,b)),{userA:a,userB:b,createdAt:FV.serverTimestamp()});tx.update(ref,{status:"accepted",updatedAt:FV.serverTimestamp()});ok=true;});
 if(!ok)return fail(r,404,"Friend request not found");await push(sender,q.user.uid,"friend_accepted","Friend request accepted","accepted your friend request");r.json({accepted:true});
});
app.get("/friends/streaks",async(q,r)=>{
 const [a,b]=await Promise.all([db.collection("friendships").where("userA","==",q.user.uid).get(),db.collection("friendships").where("userB","==",q.user.uid).get()]),ids=[...a.docs.map(d=>d.get("userB")),...b.docs.map(d=>d.get("userA"))];
 const streaks=await Promise.all(ids.map(async id=>{const u=await user(id).get(),s=await user(id).collection("dailyActivity").orderBy("date","desc").limit(60).get(),days=new Set(s.docs.map(d=>d.get("date")));let count=0,c=new Date();for(let i=0;i<60;i++){const key=c.toISOString().slice(0,10);if(!days.has(key)){if(i===0){c.setUTCDate(c.getUTCDate()-1);continue;}break;}count++;c.setUTCDate(c.getUTCDate()-1);}return{id,name:u.exists?display(u.data()):"Learny member",streak:count};}));r.json({streaks});
});
app.get("/users/search",async(q,r)=>{
 const term=String(q.query.q||"").trim().toLowerCase().slice(0,80);if(term.length<2)return r.json({users:[]});
 const [names,emails]=await Promise.all([db.collection("users").orderBy("nameLower").startAt(term).endAt(term+"\uf8ff").limit(25).get(),term.includes("@")?db.collection("users").where("email","==",term).limit(10).get():Promise.resolve({docs:[]})]);
 const docs=new Map();[...names.docs,...emails.docs].forEach(d=>{if(d.id!==q.user.uid)docs.set(d.id,d);});
 const users=await Promise.all([...docs.values()].slice(0,30).map(async d=>{const id=d.id,[followers,fa,fb,following,friend,sent]=await Promise.all([db.collection("follows").where("followedId","==",id).count().get(),db.collection("friendships").where("userA","==",id).count().get(),db.collection("friendships").where("userB","==",id).count().get(),db.collection("follows").doc(q.user.uid+"__"+id).get(),db.collection("friendships").doc(friendship(id,q.user.uid)).get(),db.collection("friendRequests").doc(q.user.uid+"__"+id).get()]);return{id,name:display(d.data()),avatar_url:d.get("avatarUrl")||null,course_ids:d.get("courseIds")||[],followers_count:followers.data().count,friends_count:fa.data().count+fb.data().count,is_following:following.exists,is_friend:friend.exists,friend_request_sent:sent.exists&&sent.get("status")==="pending"};}));r.json({users});
});
app.get("/social/followers",async(q,r)=>{const s=await db.collection("follows").where("followedId","==",q.user.uid).orderBy("createdAt","desc").limit(200).get(),users=await Promise.all(s.docs.map(async d=>{const u=await user(d.get("followerId")).get();return{id:u.id,name:u.exists?display(u.data()):"Learny member",created_at:null};}));r.json({users});});
app.get("/social/following",async(q,r)=>{const s=await db.collection("follows").where("followerId","==",q.user.uid).orderBy("createdAt","desc").limit(200).get(),users=await Promise.all(s.docs.map(async d=>{const u=await user(d.get("followedId")).get();return{id:u.id,name:u.exists?display(u.data()):"Learny member",created_at:null};}));r.json({users});});
app.post("/users/:id/follow",async(q,r)=>{if(q.params.id===q.user.uid)return fail(r,400,"You cannot follow yourself");const u=await user(q.params.id).get();if(!u.exists)return fail(r,404,"User not found");await db.collection("follows").doc(q.user.uid+"__"+q.params.id).set({followerId:q.user.uid,followedId:q.params.id,createdAt:FV.serverTimestamp()});await push(q.params.id,q.user.uid,"new_follower","New follower",display(q.user)+" started following you");r.json({following:true});});
app.delete("/users/:id/follow",async(q,r)=>{await db.collection("follows").doc(q.user.uid+"__"+q.params.id).delete();r.json({following:false});});
app.post("/devices/fcm",async(q,r)=>{const token=typeof q.body.token==="string"?q.body.token:"";if(token.length<20||token.length>4096)return fail(r,400,"Invalid FCM token");const id=crypto.createHash("sha256").update(token).digest("hex");await user(q.user.uid).collection("devices").doc(id).set({token,updatedAt:FV.serverTimestamp()});r.json({registered:true});});
app.get("/notifications",async(q,r)=>{const s=await inbox(q.user.uid).orderBy("createdAt","desc").limit(100).get(),notifications=s.docs.map(d=>({id:d.id,kind:d.get("kind"),title:d.get("title"),body:d.get("body"),payload:d.get("payload")||{},actor_name:d.get("actorName")||"Learny member",actor_avatar:null,read_at:d.get("readAt")?.toDate?.().toISOString?.()||null}));r.json({notifications,unread_count:notifications.filter(n=>!n.read_at).length});});
app.post("/notifications/:id/read",async(q,r)=>{const ref=inbox(q.user.uid).doc(q.params.id),s=await ref.get();if(!s.exists)return fail(r,404,"Notification not found");await ref.update({readAt:FV.serverTimestamp()});r.json({read:true});});
app.get("/chess/rating",async(q,r)=>{const s=await db.collection("chessRatings").doc(q.user.uid).get(),d=s.exists?s.data():{};r.json({rating:d.rating||1000,games:d.games||0,wins:d.wins||0,losses:d.losses||0,draws:d.draws||0});});
app.get("/chess/leaderboard",async(_q,r)=>{const s=await db.collection("chessRatings").orderBy("rating","desc").limit(50).get(),players=await Promise.all(s.docs.map(async d=>{const u=await user(d.id).get();return{id:d.id,name:u.exists?display(u.data()):"Learny member",rating:d.get("rating")||1000,games:d.get("games")||0,wins:d.get("wins")||0};}));r.json({players});});
app.post("/chess/queue",async(q,r)=>{
 const uid=q.user.uid,now=Date.now(),ratingDoc=await db.collection("chessRatings").doc(uid).get(),rating=ratingDoc.exists?(ratingDoc.get("rating")||1000):1000,queue=db.collection("chessQueue").doc("global"),resultRef=db.collection("chessQueueResults").doc(uid),matchRef=db.collection("chessMatches").doc();let result=null;
 await db.runTransaction(async tx=>{
  const [qs,rs]=await Promise.all([tx.get(queue),tx.get(resultRef)]);
  if(rs.exists){const mr=db.collection("chessMatches").doc(rs.get("matchId")),ms=await tx.get(mr);if(ms.exists){const d=ms.data();result={status:"matched",rating,searchRange:rs.get("searchRange")||300,waitSeconds:rs.get("waitSeconds")||0,opponentRating:rs.get("opponentRating")||1000,ratingDifference:rs.get("ratingDifference")||0,match:{id:ms.id,...d},yourColor:d.white_id===uid?"white":"black"};tx.delete(resultRef);return;}tx.delete(resultRef);}
  const players=qs.exists?(qs.get("players")||{}):{};delete players[uid];const range=t=>Math.min(300,100+Math.floor(t/10)*50);
  const candidates=Object.entries(players).filter(([,p])=>Math.abs((p.rating||1000)-rating)<=range(Math.floor((now-p.joinedAt)/1000))).sort((a,b)=>Math.abs(a[1].rating-rating)-Math.abs(b[1].rating-rating)||a[1].joinedAt-b[1].joinedAt);
  if(candidates.length){const [opponent,p]=candidates[0],white=Math.random()<.5?uid:opponent,black=white===uid?opponent:uid,d={white_id:white,black_id:black,status:"active",result:null,current_fen:new Chess().fen(),moves:[],created_at:new Date().toISOString()};tx.set(matchRef,{...d,updatedAt:FV.serverTimestamp()});tx.set(db.collection("chessQueueResults").doc(opponent),{matchId:matchRef.id,opponentRating:rating,ratingDifference:Math.abs(p.rating-rating),searchRange:range(Math.floor((now-p.joinedAt)/1000)),waitSeconds:Math.floor((now-p.joinedAt)/1000)});delete players[opponent];tx.set(queue,{players,updatedAt:FV.serverTimestamp()});result={status:"matched",rating,searchRange:range(Math.floor((now-p.joinedAt)/1000)),waitSeconds:Math.floor((now-p.joinedAt)/1000),opponentRating:p.rating,ratingDifference:Math.abs(p.rating-rating),match:{id:matchRef.id,...d},yourColor:white===uid?"white":"black"};}
  else{players[uid]={rating,joinedAt:now};tx.set(queue,{players,updatedAt:FV.serverTimestamp()});result={status:"queued",rating,searchRange:100,waitSeconds:0};}
 });r.json(result);
});
app.delete("/chess/queue",async(q,r)=>{const ref=db.collection("chessQueue").doc("global"),rr=db.collection("chessQueueResults").doc(q.user.uid);await db.runTransaction(async tx=>{const s=await tx.get(ref);if(s.exists){const p=s.get("players")||{};delete p[q.user.uid];tx.set(ref,{players:p,updatedAt:FV.serverTimestamp()});}tx.delete(rr);});r.json({status:"cancelled"});});
app.get("/chess/matches/:id",async(q,r)=>{const s=await db.collection("chessMatches").doc(q.params.id).get();if(!s.exists||![s.get("white_id"),s.get("black_id")].includes(q.user.uid))return fail(r,404,"Match not found");r.json({id:s.id,...s.data()});});
app.post("/chess/matches/:id/move",async(q,r)=>{
 const ref=db.collection("chessMatches").doc(q.params.id);let result=null,error=null;
 await db.runTransaction(async tx=>{
  const s=await tx.get(ref);
  if(!s.exists||![s.get("white_id"),s.get("black_id")].includes(q.user.uid)){error="Match not found";return;}
  const d=s.data();if(d.status!=="active"){error="Match is not active";return;}
  const game=new Chess(d.current_fen),turn=game.turn()==="w"?d.white_id:d.black_id;
  if(turn!==q.user.uid){error="It is not your turn";return;}
  try{
   const m=game.move({from:q.body.from,to:q.body.to,promotion:q.body.promotion||"q"});
   const moves=[...(d.moves||[]),{from:m.from,to:m.to,san:m.san,fen:game.fen(),by:q.user.uid,at:new Date().toISOString()}];
   const status=game.isGameOver()?"finished":"active";
   const outcome=game.isDraw()?"draw":game.isCheckmate()?(game.turn()==="w"?"black":"white"):null;
   if(status==="finished"){
    const whiteRef=db.collection("chessRatings").doc(d.white_id),blackRef=db.collection("chessRatings").doc(d.black_id);
    const [whiteSnap,blackSnap]=await Promise.all([tx.get(whiteRef),tx.get(blackRef)]);
    const wd=whiteSnap.exists?whiteSnap.data():{},bd=blackSnap.exists?blackSnap.data():{};
    const wr=wd.rating||1000,br=bd.rating||1000,expected=1/(1+Math.pow(10,(br-wr)/400));
    const score=outcome==="draw"?0.5:outcome==="white"?1:0;
    const nextW=Math.round(wr+32*(score-expected)),nextB=Math.round(br+32*((1-score)-(1-expected)));
    tx.set(whiteRef,{rating:nextW,games:(wd.games||0)+1,wins:(wd.wins||0)+(outcome==="white"?1:0),losses:(wd.losses||0)+(outcome==="black"?1:0),draws:(wd.draws||0)+(outcome==="draw"?1:0)},{merge:true});
    tx.set(blackRef,{rating:nextB,games:(bd.games||0)+1,wins:(bd.wins||0)+(outcome==="black"?1:0),losses:(bd.losses||0)+(outcome==="white"?1:0),draws:(bd.draws||0)+(outcome==="draw"?1:0)},{merge:true});
   }
   tx.update(ref,{current_fen:game.fen(),moves,status,result:outcome,updatedAt:FV.serverTimestamp()});
   result={matchId:s.id,fen:game.fen(),result:outcome,check:game.isCheck(),checkmate:game.isCheckmate()};
  }catch(_){error="Illegal chess move";}
 });
 if(error)return fail(r,400,error);r.json(result);
});
app.post("/chess/invitations",async(q,r)=>{const id=q.body.friendId;if(typeof id!=="string"||id===q.user.uid)return fail(r,400,"Invalid friend");const f=await db.collection("friendships").doc(friendship(q.user.uid,id)).get();if(!f.exists)return fail(r,403,"Chess invitations are limited to accepted friends");const ref=await db.collection("chessInvitations").add({senderId:q.user.uid,recipientId:id,status:"pending",createdAt:FV.serverTimestamp(),matchId:null});await push(id,q.user.uid,"chess_invitation","Chess challenge","A friend invited you to chess",{invitationId:ref.id});r.status(201).json({id:ref.id,status:"pending"});});
app.get("/chess/invitations",async(q,r)=>{const s=await db.collection("chessInvitations").where("recipientId","==",q.user.uid).where("status","==","pending").orderBy("createdAt","desc").get(),invitations=await Promise.all(s.docs.map(async d=>{const u=await user(d.get("senderId")).get();return{id:d.id,sender_id:d.get("senderId"),recipient_id:q.user.uid,status:d.get("status"),match_id:d.get("matchId"),sender_name:u.exists?display(u.data()):"Learny member",recipient_name:display(q.user)};}));r.json({invitations});});
app.post("/chess/invitations/:id/accept",async(q,r)=>{const ref=db.collection("chessInvitations").doc(q.params.id),mr=db.collection("chessMatches").doc();let match=null;await db.runTransaction(async tx=>{const s=await tx.get(ref);if(!s.exists||s.get("recipientId")!==q.user.uid||s.get("status")!=="pending")return;const sender=s.get("senderId"),white=Math.random()<.5?q.user.uid:sender,black=white===q.user.uid?sender:q.user.uid,d={white_id:white,black_id:black,status:"active",result:null,current_fen:new Chess().fen(),moves:[],created_at:new Date().toISOString()};tx.set(mr,{...d,updatedAt:FV.serverTimestamp()});tx.update(ref,{status:"accepted",matchId:mr.id});match={id:mr.id,...d};});if(!match)return fail(r,404,"Invitation not found");r.json({accepted:true,match});});
app.post("/chess/invitations/:id/decline",async(q,r)=>{const ref=db.collection("chessInvitations").doc(q.params.id),s=await ref.get();if(!s.exists||s.get("recipientId")!==q.user.uid||s.get("status")!=="pending")return fail(r,404,"Invitation not found");await ref.update({status:"declined"});r.json({declined:true});});
app.use((e,_q,r,_n)=>{console.error(e);r.status(500).json({error:"Internal server error"});});
exports.learnyApi=onRequest({region:"us-central1",maxInstances:20,memory:"512MiB",timeoutSeconds:60},app);
