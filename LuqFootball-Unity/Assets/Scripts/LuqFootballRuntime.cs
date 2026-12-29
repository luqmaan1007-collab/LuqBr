using System;
using UnityEngine;

namespace LuqFootball
{
    public sealed class LuqFootballRuntime : MonoBehaviour
    {
        public static LuqFootballRuntime Instance { get; private set; }
        public int HomeScore { get; private set; }
        public int AwayScore { get; private set; }
        public float MatchSeconds { get; private set; }
        public bool MatchRunning { get; private set; }
        public bool SprintEnabled { get; private set; }
        public FootballBall Ball { get; private set; }
        private FootballPlayerController human;
        private FootballAIController opponent;
        private GUIStyle hud;
        private GUIStyle button;
        private int movementFinger = -1;
        private Vector2 movementOrigin;
        private Vector2 touchMove;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        private static void Bootstrap()
        {
            if (FindFirstObjectByType<LuqFootballRuntime>() != null) return;
            new GameObject("LuqFootballRuntime").AddComponent<LuqFootballRuntime>();
        }

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            Application.targetFrameRate = 60;
            Screen.sleepTimeout = SleepTimeout.NeverSleep;
            BuildWorld();
            MatchRunning = true;
        }

        private void Update()
        {
            if (MatchRunning) MatchSeconds += Time.deltaTime;
        }

        private void BuildWorld()
        {
            RenderSettings.ambientLight = new Color(.62f, .66f, .72f);
            var light = new GameObject("Sun").AddComponent<Light>();
            light.type = LightType.Directional;
            light.intensity = 1.25f;
            light.transform.rotation = Quaternion.Euler(48, -32, 0);
            CreatePrimitive("Pitch", PrimitiveType.Cube, new Vector3(0, -.2f, 0), new Vector3(105, .4f, 68), new Color(.08f, .38f, .16f));
            for (int i = -4; i <= 4; i++)
            {
                if (i == 0) continue;
                CreatePrimitive("PitchStripe", PrimitiveType.Cube, new Vector3(0, .012f, i * 7.5f), new Vector3(105, .025f, 3.75f), new Color(.09f, .42f, .18f));
            }
            CreatePrimitive("HalfwayLine", PrimitiveType.Cube, new Vector3(0, .025f, 0), new Vector3(.12f, .03f, 68), Color.white);
            var circle = CreatePrimitive("CenterMark", PrimitiveType.Cylinder, new Vector3(0, .04f, 0), new Vector3(9, .04f, 9), Color.white);
            var cam = new GameObject("MatchCamera").AddComponent<Camera>();
            cam.transform.position = new Vector3(0, 62, -78);
            cam.transform.rotation = Quaternion.Euler(38, 0, 0);
            cam.fieldOfView = 52;
            cam.tag = "MainCamera";
            CreateGoal(-1, 0);
            CreateGoal(1, 1);
            Ball = CreatePrimitive("Football", PrimitiveType.Sphere, new Vector3(0, 1.1f, 0), Vector3.one * .72f, Color.white).AddComponent<FootballBall>();
            var home = CreatePrimitive("HomePlayer", PrimitiveType.Capsule, new Vector3(-12, 1, 0), new Vector3(1.1f, 2, 1.1f), new Color(.12f, .3f, .95f));
            human = home.AddComponent<FootballPlayerController>();
            human.IsHuman = true;
            var away = CreatePrimitive("AwayPlayer", PrimitiveType.Capsule, new Vector3(12, 1, 0), new Vector3(1.1f, 2, 1.1f), new Color(.9f, .12f, .1f));
            opponent = away.AddComponent<FootballAIController>();
            for (int i = 0; i < 9; i++)
            {
                CreatePrimitive("HomeTeammate", PrimitiveType.Capsule, new Vector3(-24 + (i % 3) * 8, 1, -24 + (i / 3) * 12), new Vector3(1, 2, 1), new Color(.12f, .3f, .95f));
                CreatePrimitive("AwayTeammate", PrimitiveType.Capsule, new Vector3(24 - (i % 3) * 8, 1, 24 - (i / 3) * 12), new Vector3(1, 2, 1), new Color(.9f, .12f, .1f));
            }
            CreatePrimitive("StadiumNorth", PrimitiveType.Cube, new Vector3(0, 4, 37), new Vector3(110, 8, 3), new Color(.16f, .18f, .22f));
            CreatePrimitive("StadiumSouth", PrimitiveType.Cube, new Vector3(0, 4, -37), new Vector3(110, 8, 3), new Color(.16f, .18f, .22f));
        }

        private void CreateGoal(int side, int scoringTeam)
        {
            var goal = new GameObject("Goal_" + side);
            goal.transform.position = new Vector3(side * 52, 1.6f, 0);
            var box = goal.AddComponent<BoxCollider>();
            box.isTrigger = true;
            box.size = new Vector3(2.5f, 4, 15);
            var scorer = goal.AddComponent<FootballGoal>();
            scorer.ScoringTeam = scoringTeam;
            foreach (float z in new[] { -7f, 7f })
                CreatePrimitive("GoalPost", PrimitiveType.Cylinder, new Vector3(side * 52, 2, z), new Vector3(.18f, 2, .18f), Color.white);
            CreatePrimitive("Crossbar", PrimitiveType.Cube, new Vector3(side * 52, 4, 0), new Vector3(.25f, .25f, 14), Color.white);
        }

        public void AddGoal(int team)
        {
            if (team == 0) HomeScore++; else AwayScore++;
            Ball.ResetBall(new Vector3(0, 1.1f, 0));
            MatchRunning = false;
            Invoke(nameof(ResumeMatch), 1.5f);
        }

        private void ResumeMatch() => MatchRunning = true;
        private GameObject CreatePrimitive(string name, PrimitiveType type, Vector3 pos, Vector3 scale, Color color)
        {
            var go = GameObject.CreatePrimitive(type);
            go.name = name;
            go.transform.position = pos;
            go.transform.localScale = scale;
            var renderer = go.GetComponent<Renderer>();
            if (renderer != null) renderer.material.color = color;
            return go;
        }

        private void OnGUI()
        {
            if (hud == null)
            {
                hud = new GUIStyle(GUI.skin.label) { fontSize = Mathf.Max(20, Screen.height / 34), alignment = TextAnchor.MiddleCenter, fontStyle = FontStyle.Bold };
                hud.normal.textColor = Color.white;
                button = new GUIStyle(GUI.skin.button) { fontSize = Mathf.Max(18, Screen.height / 42) };
            }
            GUI.Box(new Rect(Screen.width * .32f, 12, Screen.width * .36f, 58), "");
            GUI.Label(new Rect(Screen.width * .32f, 12, Screen.width * .36f, 58), $"{HomeScore}  -  {AwayScore}     {TimeSpan.FromSeconds(MatchSeconds):mm\\:ss}", hud);
            float w = Mathf.Min(150, Screen.width * .22f), h = Mathf.Min(72, Screen.height * .1f);
            if (GUI.Button(new Rect(18, Screen.height - h - 18, w, h), "PASS", button)) human.Pass();
            if (GUI.Button(new Rect(28 + w, Screen.height - h - 18, w, h), "SHOOT", button)) human.Shoot();
            if (GUI.Button(new Rect(Screen.width - w - 18, Screen.height - h - 18, w, h), SprintEnabled ? "SPRINT ON" : "SPRINT", button)) SprintEnabled = !SprintEnabled;
        }
    }

    public sealed class FootballBall : MonoBehaviour
    {
        private Rigidbody body;
        private void Awake()
        {
            var sphere = GetComponent<SphereCollider>();
            sphere.material = new PhysicMaterial { dynamicFriction = .25f, staticFriction = .3f, bounciness = .58f };
            body = gameObject.AddComponent<Rigidbody>();
            body.mass = .43f;
            body.drag = .12f;
            body.angularDrag = .08f;
            body.collisionDetectionMode = CollisionDetectionMode.ContinuousDynamic;
        }
        public void Kick(Vector3 direction, float power, float lift = .12f)
        {
            if (body == null) return;
            body.AddForce((direction.normalized + Vector3.up * lift).normalized * power, ForceMode.Impulse);
        }
        public void ResetBall(Vector3 position)
        {
            body.velocity = Vector3.zero;
            body.angularVelocity = Vector3.zero;
            transform.position = position;
        }
    }

    public sealed class FootballPlayerController : MonoBehaviour
    {
        public bool IsHuman;
        public bool SprintHeld;
        private float charge;
        private Rigidbody body;
        private void Awake()
        {
            body = gameObject.AddComponent<Rigidbody>();
            body.constraints = RigidbodyConstraints.FreezeRotation;
            body.mass = 75;
        }
        private void Update()
        {
            if (!IsHuman) return;
            Vector3 input = new Vector3(Input.GetAxisRaw("Horizontal"), 0, Input.GetAxisRaw("Vertical"));
            ReadTouchMovement();
            if (touchMove.sqrMagnitude > input.sqrMagnitude) input = new Vector3(touchMove.x, 0, touchMove.y);
            if (input.sqrMagnitude > 1) input.Normalize();
            float speed = SprintHeld || LuqFootballRuntime.Instance.SprintEnabled || Input.GetKey(KeyCode.LeftShift) ? 10 : 6;
            body.MovePosition(transform.position + input * speed * Time.deltaTime);
            if (Input.GetKeyDown(KeyCode.Space)) BeginShot();
            if (Input.GetKeyUp(KeyCode.Space)) Shoot();
            if (Input.GetKeyDown(KeyCode.E)) Pass();
        }
        private void ReadTouchMovement()
        {
            if (Input.touchCount == 0) { movementFinger = -1; touchMove = Vector2.zero; return; }
            foreach (Touch touch in Input.touches)
            {
                if (movementFinger == -1 && touch.phase == TouchPhase.Began && touch.position.x < Screen.width * .55f)
                { movementFinger = touch.fingerId; movementOrigin = touch.position; }
                if (touch.fingerId != movementFinger) continue;
                if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled)
                { movementFinger = -1; touchMove = Vector2.zero; return; }
                touchMove = Vector2.ClampMagnitude((touch.position - movementOrigin) / 85f, 1f);
            }
        }
        public void BeginShot() => charge = 0.01f;
        public void Shoot()
        {
            if (charge <= 0) charge = .25f;
            var ball = LuqFootballRuntime.Instance.Ball;
            if (Vector3.Distance(transform.position, ball.transform.position) < 3.2f)
                ball.Kick(transform.forward + Vector3.right * .18f, Mathf.Lerp(7, 23, Mathf.Clamp01(charge / 1.2f)), .28f);
            charge = 0;
        }
        public void Pass()
        {
            var ball = LuqFootballRuntime.Instance.Ball;
            if (Vector3.Distance(transform.position, ball.transform.position) < 3.2f)
                ball.Kick(transform.forward, 8, .08f);
        }
        private void OnCollisionStay(Collision collision)
        {
            if (collision.rigidbody != null && collision.gameObject.GetComponent<FootballBall>() != null && IsHuman)
                collision.rigidbody.AddForce(transform.forward * 1.2f, ForceMode.Acceleration);
        }
    }

    public sealed class FootballAIController : MonoBehaviour
    {
        private void Update()
        {
            var ball = LuqFootballRuntime.Instance.Ball;
            Vector3 target = ball.transform.position;
            target.y = transform.position.y;
            Vector3 delta = target - transform.position;
            if (delta.magnitude > 2.2f) transform.position += delta.normalized * 5.2f * Time.deltaTime;
            if (delta.magnitude < 2.6f && ball.transform.position.x < 48)
                ball.Kick(Vector3.right, 10.5f, .16f);
            transform.rotation = Quaternion.LookRotation(delta.sqrMagnitude > .01f ? delta : transform.forward);
        }
    }

    public sealed class FootballGoal : MonoBehaviour
    {
        public int ScoringTeam;
        private void OnTriggerEnter(Collider other)
        {
            if (other.GetComponent<FootballBall>() != null) LuqFootballRuntime.Instance.AddGoal(ScoringTeam);
        }
    }
}
