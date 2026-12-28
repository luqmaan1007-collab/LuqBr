import "dotenv/config";
import express from "express";
import helmet from "helmet";
import cors from "cors";
import bcrypt from "bcryptjs";
import jwt from "jsonwebtoken";
import crypto from "node:crypto";
import { readFile } from "node:fs/promises";
import pg from "pg";
import { Chess } from "chess.js";
import { createServer } from "node:http";
import { WebSocketServer, WebSocket } from "ws";
import { z } from "zod";
import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getMessaging } from "firebase-admin/messaging";

for (const key of ["DATABASE_URL","JWT_ACCESS_SECRET","JWT_REFRESH_SECRET"]) if (!process.env[key]) throw new Error("Missing environment variable: "+key);
if (process.env.JWT_ACCESS_SECRET.length<32 || process.env.JWT_REFRESH_SECRET.length<32) throw new Error("JWT secrets must be at least 32 characters.");
const pool=new pg.Pool({connectionString:process.env.DATABASE_URL,ssl:process.env.PGSSL==="false"?false:{rejectUnauthorized:true}});
const realtimeClients=new Map();
let firebaseMessaging=null;
if(process.env.FIREBASE_SERVICE_ACCOUNT_JSON){
 const serviceAccount=JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON);
 if(!getApps().length)initializeApp({credential:cert(serviceAccount)});
 firebaseMessaging=getMessaging();
}
async function sendPush(userId,title,body,data={}){
 try {
  if(!firebaseMessaging)return;
  const found=await pool.query("SELECT token FROM device_push_tokens WHERE user_id=$1",[userId]);
  const tokens=found.rows.map(row=>row.token);
  if(!tokens.length)return;
  const response=await firebaseMessaging.sendEachForMulticast({tokens,notification:{title,body},data:Object.fromEntries(Object.entries(data).map(([k,v])=>[k,String(v)]))});
  const invalid=response.responses.map((item,index)=>({item,token:tokens[index]})).filter(x=>x.item.error&&["messaging/invalid-registration-token","messaging/registration-token-not-registered"].includes(x.item.error.code)).map(x=>x.token);
  if(invalid.length)await pool.query("DELETE FROM device_push_tokens WHERE token=ANY($1::text[])",[invalid]);
 } catch(error) { console.error("FCM push delivery failed:",error.message); }
}

function broadcastMatch(matchId,payload,players){for(const id of players){for(const socket of realtimeClients.get(id)||[]){if(socket.readyState===WebSocket.OPEN)socket.send(JSON.stringify({type:"match.updated",matchId,...payload}));}}}
const app=express(); app.use(helmet()); app.use(cors({origin:(process.env.CORS_ORIGIN||"").split(",").filter(Boolean)})); app.use(express.json({limit:"32kb"}));
const credentials=z.object({email:z.string().email().max(254),password:z.string().min(8).max(128)});
const digest=s=>crypto.createHash("sha256").update(s).digest("hex");
const access=user=>jwt.sign({sub:user.id,email:user.email},process.env.JWT_ACCESS_SECRET,{expiresIn:"15m",issuer:"dojomaster",audience:"dojomaster-api"});
const refresh=user=>jwt.sign({sub:user.id,jti:crypto.randomUUID()},process.env.JWT_REFRESH_SECRET,{expiresIn:"30d",issuer:"dojomaster",audience:"dojomaster-refresh"});
async function session(user,res,status=200){const token=refresh(user),claims=jwt.decode(token);await pool.query("INSERT INTO refresh_tokens(user_id,token_hash,expires_at) VALUES($1,$2,to_timestamp($3))",[user.id,digest(token),claims.exp]);return res.status(status).json({accessToken:access(user),refreshToken:token,expiresIn:900,user:{id:user.id,name:user.name,email:user.email}});}
function auth(req,res,next){const value=req.headers.authorization||"";if(!value.startsWith("Bearer "))return res.status(401).json({error:"Bearer token required"});try{req.user=jwt.verify(value.slice(7),process.env.JWT_ACCESS_SECRET,{issuer:"dojomaster",audience:"dojomaster-api"});next();}catch{return res.status(401).json({error:"Invalid or expired access token"});}}
app.get("/health",(_q,r)=>r.json({status:"ok"}));
app.post("/auth/register",async(req,res,next)=>{try{const input=credentials.extend({name:z.string().trim().min(1).max(80)}).parse(req.body);const pass=await bcrypt.hash(input.password,12);const result=await pool.query("INSERT INTO users(name,email,password_hash) VALUES($1,lower($2),$3) RETURNING id,name,email",[input.name,input.email,pass]);return session(result.rows[0],res,201);}catch(e){if(e.code==="23505")return res.status(409).json({error:"Email already registered"});next(e);}});
app.post("/auth/login",async(req,res,next)=>{try{const input=credentials.parse(req.body);const result=await pool.query("SELECT id,name,email,password_hash FROM users WHERE email=lower($1)",[input.email]);const user=result.rows[0];if(!user||!(await bcrypt.compare(input.password,user.password_hash)))return res.status(401).json({error:"Email or password is incorrect"});delete user.password_hash;return session(user,res);}catch(e){next(e);}});
app.post("/auth/refresh",async(req,res,next)=>{const client=await pool.connect();try{const token=z.object({refreshToken:z.string().min(20)}).parse(req.body).refreshToken;const claims=jwt.verify(token,process.env.JWT_REFRESH_SECRET,{issuer:"dojomaster",audience:"dojomaster-refresh"});await client.query("BEGIN");const old=await client.query("SELECT id FROM refresh_tokens WHERE token_hash=$1 AND user_id=$2 AND revoked_at IS NULL AND expires_at>now() FOR UPDATE",[digest(token),claims.sub]);if(!old.rowCount){await client.query("ROLLBACK");return res.status(401).json({error:"Refresh token expired or revoked"});}await client.query("UPDATE refresh_tokens SET revoked_at=now() WHERE id=$1",[old.rows[0].id]);const found=await client.query("SELECT id,name,email FROM users WHERE id=$1",[claims.sub]);const user=found.rows[0];const nextToken=refresh(user),nextClaims=jwt.decode(nextToken);await client.query("INSERT INTO refresh_tokens(user_id,token_hash,expires_at) VALUES($1,$2,to_timestamp($3))",[user.id,digest(nextToken),nextClaims.exp]);await client.query("COMMIT");return res.json({accessToken:access(user),refreshToken:nextToken,expiresIn:900});}catch(e){await client.query("ROLLBACK");if(e.name==="JsonWebTokenError"||e.name==="TokenExpiredError")return res.status(401).json({error:"Invalid refresh token"});next(e);}finally{client.release();}});
app.post("/auth/logout",async(req,res,next)=>{try{const token=req.body?.refreshToken;if(typeof token==="string")await pool.query("UPDATE refresh_tokens SET revoked_at=now() WHERE token_hash=$1 AND revoked_at IS NULL",[digest(token)]);res.status(204).end();}catch(e){next(e);}});
app.get("/me",auth,async(req,res,next)=>{try{const r=await pool.query("SELECT id,name,email,created_at FROM users WHERE id=$1",[req.user.sub]);res.json(r.rows[0]||null);}catch(e){next(e);}});
app.get("/profile",auth,async(req,res,next)=>{try{
 const r=await pool.query("SELECT u.id,u.name,u.email,u.avatar_url,u.course_ids,(SELECT COUNT(*)::int FROM user_follows f WHERE f.followed_id=u.id) AS followers_count,(SELECT COUNT(*)::int FROM user_follows f WHERE f.follower_id=u.id) AS following_count,(SELECT COUNT(*)::int FROM friend_requests fr WHERE (fr.sender_id=u.id OR fr.receiver_id=u.id) AND fr.status='accepted') AS friends_count FROM users u WHERE u.id=$1",[req.user.sub]);res.json(r.rows[0]||null);
}catch(e){next(e);}});
app.put("/profile",auth,async(req,res,next)=>{try{
 const input=z.object({name:z.string().trim().min(1).max(80).optional(),avatarUrl:z.string().url().max(1000).nullable().optional(),courseIds:z.array(z.string().trim().min(1).max(80)).max(40).optional()}).parse(req.body);
 const r=await pool.query("UPDATE users SET name=COALESCE($2,name),avatar_url=CASE WHEN $3::boolean THEN $4 ELSE avatar_url END,course_ids=COALESCE($5,course_ids) WHERE id=$1 RETURNING id,name,avatar_url,course_ids",[req.user.sub,input.name,input.avatarUrl!==undefined,input.avatarUrl??null,input.courseIds??null]);res.json(r.rows[0]);
}catch(e){next(e);}});
app.get("/notifications",auth,async(req,res,next)=>{try{
 const r=await pool.query("SELECT n.id,n.kind,n.title,n.body,n.payload,n.created_at,n.read_at,COALESCE(u.name,'Learny member') AS actor_name,u.avatar_url AS actor_avatar FROM user_notifications n LEFT JOIN users u ON u.id=n.actor_id WHERE n.user_id=$1 ORDER BY n.created_at DESC LIMIT 100",[req.user.sub]);
 const unread=await pool.query("SELECT COUNT(*)::int AS count FROM user_notifications WHERE user_id=$1 AND read_at IS NULL",[req.user.sub]);res.json({notifications:r.rows,unread_count:unread.rows[0].count});
}catch(e){next(e);}});
app.post("/notifications/:id/read",auth,async(req,res,next)=>{try{
 const r=await pool.query("UPDATE user_notifications SET read_at=COALESCE(read_at,now()) WHERE id=$1 AND user_id=$2 RETURNING id",[z.string().uuid().parse(req.params.id),req.user.sub]);if(!r.rowCount)return res.status(404).json({error:"Notification not found"});res.json({read:true});
}catch(e){next(e);}});
app.get("/progress",auth,async(req,res,next)=>{try{const r=await pool.query("SELECT lesson_id,completed_at,xp FROM learning_progress WHERE user_id=$1 ORDER BY completed_at DESC",[req.user.sub]);res.json({lessons:r.rows,totalXP:r.rows.reduce((n,x)=>n+x.xp,0)});}catch(e){next(e);}});
app.post("/progress/complete",auth,async(req,res,next)=>{try{const id=z.string().min(1).max(160).parse(req.body.lessonId);const r=await pool.query("INSERT INTO learning_progress(user_id,lesson_id) VALUES($1,$2) ON CONFLICT DO NOTHING RETURNING lesson_id,completed_at,xp",[req.user.sub,id]);if(r.rowCount){await pool.query("INSERT INTO daily_activity(user_id,activity_date,xp_earned) VALUES($1,CURRENT_DATE,25) ON CONFLICT(user_id,activity_date) DO UPDATE SET xp_earned=daily_activity.xp_earned+25",[req.user.sub]);await pool.query("INSERT INTO jewel_wallets(user_id,balance) VALUES($1,10) ON CONFLICT(user_id) DO UPDATE SET balance=jewel_wallets.balance+10,updated_at=now()",[req.user.sub]);}await pool.query("INSERT INTO jewel_wallets(user_id,balance) VALUES($1,0) ON CONFLICT(user_id) DO NOTHING",[req.user.sub]);const wallet=await pool.query("SELECT balance FROM jewel_wallets WHERE user_id=$1",[req.user.sub]);res.status(r.rowCount?201:200).json({completed:!!r.rowCount,lesson:r.rows[0]||null,walletBalance:wallet.rows[0].balance});}catch(e){next(e);}});
app.get("/videos/favorites",auth,async(req,res,next)=>{try{const r=await pool.query("SELECT video_id,saved_at FROM saved_videos WHERE user_id=$1 ORDER BY saved_at DESC",[req.user.sub]);res.json(r.rows);}catch(e){next(e);}});
app.put("/videos/favorites/:id",auth,async(req,res,next)=>{try{const id=z.string().min(1).max(180).parse(req.params.id);await pool.query("INSERT INTO saved_videos(user_id,video_id) VALUES($1,$2) ON CONFLICT DO NOTHING",[req.user.sub,id]);res.status(204).end();}catch(e){next(e);}});
app.delete("/videos/favorites/:id",auth,async(req,res,next)=>{try{await pool.query("DELETE FROM saved_videos WHERE user_id=$1 AND video_id=$2",[req.user.sub,req.params.id]);res.status(204).end();}catch(e){next(e);}});

app.post("/devices/fcm",auth,async(req,res,next)=>{try{
 const token=z.string().min(20).max(4096).parse(req.body.token);
 await pool.query("INSERT INTO device_push_tokens(token,user_id) VALUES($1,$2) ON CONFLICT(token) DO UPDATE SET user_id=EXCLUDED.user_id,updated_at=now()",[token,req.user.sub]);
 res.json({registered:true});
}catch(e){next(e);}});
app.get("/wallet",auth,async(req,res,next)=>{try{
 await pool.query("INSERT INTO jewel_wallets(user_id,balance) VALUES($1,0) ON CONFLICT(user_id) DO NOTHING",[req.user.sub]);
 const r=await pool.query("SELECT balance FROM jewel_wallets WHERE user_id=$1",[req.user.sub]);res.json({balance:r.rows[0].balance});
}catch(e){next(e);}});
app.post("/wallet/spend",auth,async(req,res,next)=>{try{
 const purpose=z.enum(["energy_refill","double_xp","streak_restore"]).parse(req.body.purpose);
 const costs={energy_refill:20,double_xp:50,streak_restore:100};
 await pool.query("INSERT INTO jewel_wallets(user_id,balance) VALUES($1,0) ON CONFLICT(user_id) DO NOTHING",[req.user.sub]);
 const r=await pool.query("UPDATE jewel_wallets SET balance=balance-$2,updated_at=now() WHERE user_id=$1 AND balance >= $2 RETURNING balance",[req.user.sub,costs[purpose]]);
 if(!r.rowCount)return res.status(400).json({error:"Not enough jewels"});
 res.json({balance:r.rows[0].balance,purpose,cost:costs[purpose]});
}catch(e){next(e);}});
app.post("/wallet/gift",auth,async(req,res,next)=>{const client=await pool.connect();try{
 const input=z.object({friendId:z.string().uuid(),amount:z.number().int().min(1).max(1000)}).parse(req.body);
 await client.query("BEGIN");
 const friend=await client.query("SELECT 1 FROM friend_requests WHERE status='accepted' AND ((sender_id=$1 AND receiver_id=$2) OR (sender_id=$2 AND receiver_id=$1))",[req.user.sub,input.friendId]);
 if(!friend.rowCount){await client.query("ROLLBACK");return res.status(403).json({error:"Jewels can only be sent to accepted friends"});}
 await client.query("INSERT INTO jewel_wallets(user_id,balance) VALUES($1,0),($2,0) ON CONFLICT(user_id) DO NOTHING",[req.user.sub,input.friendId]);
 const debit=await client.query("UPDATE jewel_wallets SET balance=balance-$2,updated_at=now() WHERE user_id=$1 AND balance >= $2 RETURNING balance",[req.user.sub,input.amount]);
 if(!debit.rowCount){await client.query("ROLLBACK");return res.status(400).json({error:"Not enough jewels"});}
 const credit=await client.query("UPDATE jewel_wallets SET balance=balance+$2,updated_at=now() WHERE user_id=$1 RETURNING balance",[input.friendId,input.amount]);
 await client.query("INSERT INTO jewel_transfers(sender_id,recipient_id,amount) VALUES($1,$2,$3)",[req.user.sub,input.friendId,input.amount]);
 await client.query("INSERT INTO user_notifications(user_id,actor_id,kind,title,body,payload) VALUES($1,$2,'jewel_gift','You received jewels',$3,$4)",[input.friendId,req.user.sub,"sent you "+input.amount+" jewels",JSON.stringify({amount:input.amount})]);
 await client.query("COMMIT");await sendPush(input.friendId,"You received jewels","A friend sent you "+input.amount+" jewels",{kind:"jewel_gift",amount:input.amount});res.json({sent:input.amount,senderBalance:debit.rows[0].balance,recipientBalance:credit.rows[0].balance});
}catch(e){await client.query("ROLLBACK");next(e);}finally{client.release();}});
app.get("/friends",auth,async(req,res,next)=>{try{
 const r=await pool.query("SELECT u.id,u.name,u.email,fr.created_at FROM friend_requests fr JOIN users u ON u.id=CASE WHEN fr.sender_id=$1 THEN fr.receiver_id ELSE fr.sender_id END WHERE (fr.sender_id=$1 OR fr.receiver_id=$1) AND fr.status='accepted' ORDER BY u.name",[req.user.sub]);
 res.json({friends:r.rows});
}catch(e){next(e);}});
app.get("/friends/requests",auth,async(req,res,next)=>{try{
 const r=await pool.query("SELECT fr.id,fr.sender_id,u.name,u.email,fr.created_at FROM friend_requests fr JOIN users u ON u.id=fr.sender_id WHERE fr.receiver_id=$1 AND fr.status='pending' ORDER BY fr.created_at DESC",[req.user.sub]);
 res.json({requests:r.rows});
}catch(e){next(e);}});
app.post("/friends/request",auth,async(req,res,next)=>{try{
 const target=req.body.userId?z.string().uuid().parse(req.body.userId):null;
 const email=target?null:z.string().email().max(254).parse(req.body.email).toLowerCase();
 const found=target?await pool.query("SELECT id FROM users WHERE id=$1",[target]):await pool.query("SELECT id FROM users WHERE email=$1",[email]);
 if(!found.rowCount)return res.status(404).json({error:"No account found for that email"});
 if(found.rows[0].id===req.user.sub)return res.status(400).json({error:"You cannot add yourself"});
 const r=await pool.query("INSERT INTO friend_requests(sender_id,receiver_id) VALUES($1,$2) ON CONFLICT(sender_id,receiver_id) DO UPDATE SET status='pending',updated_at=now() RETURNING id,status",[req.user.sub,found.rows[0].id]);
 await pool.query("INSERT INTO user_notifications(user_id,actor_id,kind,title,body,payload) VALUES($1,$2,'friend_request','Friend request','sent you a friend request',$3)",[found.rows[0].id,req.user.sub,JSON.stringify({requestId:r.rows[0].id})]);
 await sendPush(found.rows[0].id,"Friend request","Someone sent you a friend request",{kind:"friend_request",requestId:r.rows[0].id});
 res.status(201).json(r.rows[0]);
}catch(e){next(e);}});
app.post("/friends/requests/:id/accept",auth,async(req,res,next)=>{try{
 const r=await pool.query("UPDATE friend_requests SET status='accepted',updated_at=now() WHERE id=$1 AND receiver_id=$2 AND status='pending' RETURNING id",[z.string().uuid().parse(req.params.id),req.user.sub]);
 if(!r.rowCount)return res.status(404).json({error:"Friend request not found"});
 res.json({accepted:true});
}catch(e){next(e);}});
app.get("/friends/streaks",auth,async(req,res,next)=>{try{
 const r=await pool.query(`WITH friend_ids AS (
  SELECT CASE WHEN sender_id=$1 THEN receiver_id ELSE sender_id END AS user_id
  FROM friend_requests WHERE (sender_id=$1 OR receiver_id=$1) AND status='accepted'
 ), latest AS (
  SELECT d.user_id,MAX(d.activity_date) AS last_day FROM daily_activity d JOIN friend_ids f ON f.user_id=d.user_id GROUP BY d.user_id
 ), ranked AS (
  SELECT d.user_id,d.activity_date,l.last_day,ROW_NUMBER() OVER(PARTITION BY d.user_id ORDER BY d.activity_date DESC) AS rn
  FROM daily_activity d JOIN latest l ON l.user_id=d.user_id WHERE d.activity_date>=CURRENT_DATE-60
 ), streaks AS (
  SELECT user_id,last_day,COUNT(*) FILTER(WHERE activity_date=last_day-(rn-1)::int) AS streak FROM ranked GROUP BY user_id,last_day
 )
 SELECT u.id,u.name,CASE WHEN s.last_day>=CURRENT_DATE-1 THEN s.streak ELSE 0 END AS streak,s.last_day
 FROM friend_ids f JOIN users u ON u.id=f.user_id LEFT JOIN streaks s ON s.user_id=f.user_id ORDER BY streak DESC,u.name`,[req.user.sub]);
 res.json({streaks:r.rows});
}catch(e){next(e);}});

app.get("/users/search",auth,async(req,res,next)=>{try{
 const q=z.string().trim().min(2).max(80).parse(String(req.query.q||""));
 const r=await pool.query(`SELECT u.id,u.name,u.avatar_url,u.course_ids,(SELECT COUNT(*)::int FROM user_follows f WHERE f.followed_id=u.id) AS followers_count,(SELECT COUNT(*)::int FROM friend_requests fr WHERE (fr.sender_id=u.id OR fr.receiver_id=u.id) AND fr.status='accepted') AS friends_count,EXISTS(SELECT 1 FROM user_follows f WHERE f.follower_id=$1 AND f.followed_id=u.id) AS is_following,EXISTS(SELECT 1 FROM friend_requests fr WHERE ((fr.sender_id=$1 AND fr.receiver_id=u.id) OR (fr.sender_id=u.id AND fr.receiver_id=$1)) AND fr.status='accepted') AS is_friend,EXISTS(SELECT 1 FROM friend_requests fr WHERE fr.sender_id=$1 AND fr.receiver_id=u.id AND fr.status='pending') AS friend_request_sent FROM users u WHERE u.id<>$1 AND (u.name ILIKE $2 OR u.email ILIKE $2) ORDER BY u.name LIMIT 30`,[req.user.sub,"%"+q+"%"]);
 res.json({users:r.rows});
}catch(e){next(e);}});
app.get("/social/followers",auth,async(req,res,next)=>{try{
 const r=await pool.query("SELECT u.id,u.name,f.created_at FROM user_follows f JOIN users u ON u.id=f.follower_id WHERE f.followed_id=$1 ORDER BY f.created_at DESC LIMIT 200",[req.user.sub]);
 res.json({users:r.rows});
}catch(e){next(e);}});
app.get("/social/following",auth,async(req,res,next)=>{try{
 const r=await pool.query("SELECT u.id,u.name,f.created_at FROM user_follows f JOIN users u ON u.id=f.followed_id WHERE f.follower_id=$1 ORDER BY f.created_at DESC LIMIT 200",[req.user.sub]);
 res.json({users:r.rows});
}catch(e){next(e);}});
app.post("/users/:id/follow",auth,async(req,res,next)=>{try{
 const id=z.string().uuid().parse(req.params.id);
 if(id===req.user.sub)return res.status(400).json({error:"You cannot follow yourself"});
 const found=await pool.query("SELECT id FROM users WHERE id=$1",[id]);
 if(!found.rowCount)return res.status(404).json({error:"User not found"});
 await pool.query("INSERT INTO user_follows(follower_id,followed_id) VALUES($1,$2) ON CONFLICT DO NOTHING",[req.user.sub,id]);
 await pool.query("INSERT INTO user_notifications(user_id,actor_id,kind,title,body,payload) VALUES($1,$2,'new_follower','New follower','started following you',$3)",[id,req.user.sub,JSON.stringify({userId:req.user.sub})]);
 await sendPush(id,"New follower","Someone started following you",{kind:"new_follower",userId:req.user.sub});
 res.status(201).json({following:true});
}catch(e){next(e);}});
app.delete("/users/:id/follow",auth,async(req,res,next)=>{try{
 const id=z.string().uuid().parse(req.params.id);
 await pool.query("DELETE FROM user_follows WHERE follower_id=$1 AND followed_id=$2",[req.user.sub,id]);
 res.json({following:false});
}catch(e){next(e);}});

app.get("/chess/invitations",auth,async(req,res,next)=>{try{
 const r=await pool.query(`SELECT i.id,i.sender_id,i.recipient_id,i.status,i.match_id,i.created_at,s.name AS sender_name,t.name AS recipient_name
 FROM chess_invitations i JOIN users s ON s.id=i.sender_id JOIN users t ON t.id=i.recipient_id
 WHERE i.recipient_id=$1 AND i.status='pending'
 ORDER BY i.created_at DESC LIMIT 100`,[req.user.sub]);
 res.json({invitations:r.rows});
}catch(e){next(e);}});
app.post("/chess/invitations",auth,async(req,res,next)=>{try{
 const friendId=z.string().uuid().parse(req.body.friendId);
 if(friendId===req.user.sub)return res.status(400).json({error:"You cannot invite yourself"});
 const friend=await pool.query(`SELECT 1 FROM friend_requests WHERE status='accepted' AND ((sender_id=$1 AND receiver_id=$2) OR (sender_id=$2 AND receiver_id=$1))`,[req.user.sub,friendId]);
 if(!friend.rowCount)return res.status(403).json({error:"Chess invitations can only be sent to accepted friends"});
 const active=await pool.query("SELECT id FROM chess_invitations WHERE sender_id=$1 AND recipient_id=$2 AND status='pending' AND created_at>now()-interval '10 minutes' LIMIT 1",[req.user.sub,friendId]);
 if(active.rowCount)return res.status(409).json({error:"An invitation is already pending"});
 const r=await pool.query("INSERT INTO chess_invitations(sender_id,recipient_id) VALUES($1,$2) RETURNING id,status,created_at",[req.user.sub,friendId]);
 await pool.query("INSERT INTO user_notifications(user_id,actor_id,kind,title,body,payload) VALUES($1,$2,'chess_invite','Chess invitation','invited you to a chess game',$3)",[friendId,req.user.sub,JSON.stringify({invitationId:r.rows[0].id})]);
 await sendPush(friendId,"Chess invitation","A friend invited you to a chess game",{kind:"chess_invite",invitationId:r.rows[0].id});
 res.status(201).json(r.rows[0]);
}catch(e){next(e);}});
app.post("/chess/invitations/:id/accept",auth,async(req,res,next)=>{const client=await pool.connect();try{
 const id=z.string().uuid().parse(req.params.id);
 await client.query("BEGIN");
 const found=await client.query("SELECT * FROM chess_invitations WHERE id=$1 AND recipient_id=$2 AND status='pending' FOR UPDATE",[id,req.user.sub]);
 if(!found.rowCount){await client.query("ROLLBACK");return res.status(404).json({error:"Invitation not found or no longer pending"});}
 const invite=found.rows[0];
 const white=Math.random()<0.5?invite.sender_id:invite.recipient_id,black=white===invite.sender_id?invite.recipient_id:invite.sender_id;
 const match=await client.query("INSERT INTO chess_matches(white_id,black_id) VALUES($1,$2) RETURNING id,white_id,black_id,status,current_fen,moves,created_at",[white,black]);
 await client.query("UPDATE chess_invitations SET status='accepted',match_id=$1,updated_at=now() WHERE id=$2",[match.rows[0].id,id]);
 await client.query("UPDATE chess_invitations SET status='expired',updated_at=now() WHERE id<>$1 AND status='pending' AND ((sender_id=$2 AND recipient_id=$3) OR (sender_id=$3 AND recipient_id=$2))",[id,invite.sender_id,invite.recipient_id]);
 await client.query("COMMIT");
 return res.status(201).json({status:"matched",match:match.rows[0],yourColor:white===req.user.sub?"white":"black"});
}catch(e){await client.query("ROLLBACK");next(e);}finally{client.release();}});
app.post("/chess/invitations/:id/decline",auth,async(req,res,next)=>{try{
 const r=await pool.query("UPDATE chess_invitations SET status='declined',updated_at=now() WHERE id=$1 AND recipient_id=$2 AND status='pending' RETURNING id",[z.string().uuid().parse(req.params.id),req.user.sub]);
 if(!r.rowCount)return res.status(404).json({error:"Invitation not found or no longer pending"});
 res.json({declined:true});
}catch(e){next(e);}});

app.get("/chess/leaderboard",async(_req,res,next)=>{try{
 const r=await pool.query("SELECT u.id,u.name,COALESCE(cr.rating,1000) AS rating,COALESCE(cr.games,0) AS games,COALESCE(cr.wins,0) AS wins FROM users u LEFT JOIN chess_ratings cr ON cr.user_id=u.id ORDER BY rating DESC,games DESC LIMIT 100");
 res.json({players:r.rows});
}catch(e){next(e);}});
app.get("/chess/rating",auth,async(req,res,next)=>{try{
 const r=await pool.query("INSERT INTO chess_ratings(user_id) VALUES($1) ON CONFLICT(user_id) DO UPDATE SET user_id=EXCLUDED.user_id RETURNING rating,games,wins,losses,draws",[req.user.sub]);
 res.json(r.rows[0]);
}catch(e){next(e);}});
app.post("/chess/queue",auth,async(req,res,next)=>{const client=await pool.connect();try{
 await client.query("BEGIN");
 await client.query("SELECT pg_advisory_xact_lock(882711)");
 await client.query("DELETE FROM chess_queue WHERE queued_at < now()-interval '3 minutes'");
 const me=await client.query("INSERT INTO chess_ratings(user_id) VALUES($1) ON CONFLICT(user_id) DO UPDATE SET user_id=EXCLUDED.user_id RETURNING rating",[req.user.sub]);
 const rating=me.rows[0].rating;
 await client.query("INSERT INTO chess_queue(user_id,rating) VALUES($1,$2) ON CONFLICT(user_id) DO UPDATE SET rating=EXCLUDED.rating",[req.user.sub,rating]);
 const waiting=await client.query("SELECT GREATEST(0,EXTRACT(EPOCH FROM (now()-queued_at))::int) AS wait_seconds FROM chess_queue WHERE user_id=$1",[req.user.sub]);
 const waitSeconds=waiting.rows[0]?.wait_seconds ?? 0;
 const searchRange=Math.min(300,100+Math.floor(waitSeconds/10)*50);
 const opponent=await client.query(
  "SELECT q.user_id,q.rating,GREATEST(0,EXTRACT(EPOCH FROM (now()-q.queued_at))::int) AS opponent_wait_seconds FROM chess_queue q WHERE q.user_id<>$1 AND q.queued_at>now()-interval '3 minutes' AND abs(q.rating-$2)<=GREATEST($3,LEAST(300,100+FLOOR(EXTRACT(EPOCH FROM (now()-q.queued_at))/10)*50)) ORDER BY abs(q.rating-$2),q.queued_at LIMIT 1 FOR UPDATE SKIP LOCKED",
  [req.user.sub,rating,searchRange]
 );
 if(!opponent.rowCount){await client.query("COMMIT");return res.status(202).json({status:"queued",rating,searchRange,waitSeconds});}
 const other=opponent.rows[0].user_id,opponentRating=opponent.rows[0].rating;
 const white=Math.random()<0.5?req.user.sub:other,black=white===req.user.sub?other:req.user.sub;
 const match=await client.query("INSERT INTO chess_matches(white_id,black_id) VALUES($1,$2) RETURNING id,white_id,black_id,status,current_fen,moves,created_at",[white,black]);
 await client.query("DELETE FROM chess_queue WHERE user_id IN ($1,$2)",[req.user.sub,other]);
 await client.query("COMMIT");
 return res.status(201).json({status:"matched",match:match.rows[0],yourColor:white===req.user.sub?"white":"black",rating,opponentRating,ratingDifference:Math.abs(rating-opponentRating),searchRange,waitSeconds,opponentWaitSeconds:Number(opponent.rows[0].opponent_wait_seconds)||0});
}catch(e){await client.query("ROLLBACK");next(e);}finally{client.release();}});
app.delete("/chess/queue",auth,async(req,res,next)=>{try{await pool.query("DELETE FROM chess_queue WHERE user_id=$1",[req.user.sub]);res.json({status:"cancelled"});}catch(e){next(e);}});
app.get("/chess/matches/:id",auth,async(req,res,next)=>{try{
 const r=await pool.query("SELECT id,white_id,black_id,status,result,current_fen,moves,created_at,finished_at FROM chess_matches WHERE id=$1 AND (white_id=$2 OR black_id=$2)",[z.string().uuid().parse(req.params.id),req.user.sub]);
 if(!r.rowCount)return res.status(404).json({error:"Match not found"});
 res.json(r.rows[0]);
}catch(e){next(e);}});
app.post("/chess/matches/:id/move",auth,async(req,res,next)=>{const client=await pool.connect();try{
 const id=z.string().uuid().parse(req.params.id),input=z.object({from:z.string().regex(/^[a-h][1-8]$/),to:z.string().regex(/^[a-h][1-8]$/),promotion:z.enum(["q","r","b","n"]).optional()}).parse(req.body);
 await client.query("BEGIN");
 const found=await client.query("SELECT * FROM chess_matches WHERE id=$1 AND status='active' AND (white_id=$2 OR black_id=$2) FOR UPDATE",[id,req.user.sub]);
 if(!found.rowCount){await client.query("ROLLBACK");return res.status(404).json({error:"Active match not found"});}
 const match=found.rows[0],isWhite=match.white_id===req.user.sub;
 const game=new Chess(match.current_fen);
 if((game.turn()==="w")!==isWhite){await client.query("ROLLBACK");return res.status(409).json({error:"It is not your turn"});}
 const movingPiece=game.get(input.from);const promotion=input.promotion||(movingPiece?.type==="p"&&(input.to[1]==="8"||input.to[1]==="1")?"q":undefined);let move;try{move=game.move({...input,promotion});}catch{move=null;}
 if(!move){await client.query("ROLLBACK");return res.status(400).json({error:"Illegal chess move"});}
 const moves=[...(match.moves||[]),{from:move.from,to:move.to,san:move.san,fen:game.fen(),by:req.user.sub,at:new Date().toISOString()}];
 let result=null;
 if(game.isCheckmate())result=isWhite?"white":"black";else if(game.isDraw())result="draw";
 await client.query("UPDATE chess_matches SET current_fen=$1,moves=$2::jsonb,status=$3,result=$4,finished_at=CASE WHEN $3='finished' THEN now() ELSE NULL END WHERE id=$5",[game.fen(),JSON.stringify(moves),result?"finished":"active",result,id]);
 if(result){
  const whiteId=match.white_id,blackId=match.black_id;
  const ratings=await client.query("INSERT INTO chess_ratings(user_id) VALUES($1),($2) ON CONFLICT(user_id) DO NOTHING",[whiteId,blackId]);
  const pair=await client.query("SELECT user_id,rating FROM chess_ratings WHERE user_id IN ($1,$2) FOR UPDATE",[whiteId,blackId]);
  const rw=pair.rows.find(x=>x.user_id===whiteId).rating,rb=pair.rows.find(x=>x.user_id===blackId).rating;
  const expectedW=1/(1+Math.pow(10,(rb-rw)/400)),scoreW=result==="white"?1:result==="black"?0:0.5;
  const nextW=Math.max(100,Math.round(rw+24*(scoreW-expectedW))),nextB=Math.max(100,Math.round(rb+24*((1-scoreW)-(1-expectedW))));
  await client.query("UPDATE chess_ratings SET rating=$1,games=games+1,wins=wins+$2,losses=losses+$3,draws=draws+$4,updated_at=now() WHERE user_id=$5",[nextW,result==="white"?1:0,result==="black"?1:0,result==="draw"?1:0,whiteId]);
  await client.query("UPDATE chess_ratings SET rating=$1,games=games+1,wins=wins+$2,losses=losses+$3,draws=draws+$4,updated_at=now() WHERE user_id=$5",[nextB,result==="black"?1:0,result==="white"?1:0,result==="draw"?1:0,blackId]);
 }
 await client.query("COMMIT");
 broadcastMatch(id,{fen:game.fen(),moves,result,check:game.isCheck(),checkmate:game.isCheckmate()},[match.white_id,match.black_id]);
 res.json({matchId:id,fen:game.fen(),moves,result,check:game.isCheck(),checkmate:game.isCheckmate()});
}catch(e){await client.query("ROLLBACK");next(e);}finally{client.release();}});

app.use((e,_q,r,_n)=>{console.error(e);if(e instanceof z.ZodError)return r.status(400).json({error:"Invalid request",details:e.issues});r.status(500).json({error:"Internal server error"});});
await pool.query(await readFile(new URL("../schema.sql",import.meta.url),"utf8"));
const httpServer=createServer(app);
const sockets=new WebSocketServer({noServer:true});
httpServer.on("upgrade",(request,socket,head)=>{
 try{
  const url=new URL(request.url,"http://localhost");
  if(url.pathname!=="/realtime"){socket.destroy();return;}
  const token=url.searchParams.get("token")||"";
  const claims=jwt.verify(token,process.env.JWT_ACCESS_SECRET,{issuer:"dojomaster",audience:"dojomaster-api"});
  sockets.handleUpgrade(request,socket,head,ws=>{
   const userId=claims.sub;
   if(!realtimeClients.has(userId))realtimeClients.set(userId,new Set());
   realtimeClients.get(userId).add(ws);
   ws.send(JSON.stringify({type:"connected"}));
   ws.on("close",()=>{const set=realtimeClients.get(userId);if(set){set.delete(ws);if(!set.size)realtimeClients.delete(userId);}});
   ws.on("message",raw=>{try{const data=JSON.parse(raw.toString());if(data.type==="ping")ws.send(JSON.stringify({type:"pong"}));}catch{}});
  });
 }catch{socket.write("HTTP/1.1 401 Unauthorized\\r\\n\\r\\n");socket.destroy();}
});
httpServer.listen(Number(process.env.PORT||8788),()=>console.log("DojoMaster API and chess realtime server ready"));