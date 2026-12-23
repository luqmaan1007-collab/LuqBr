# AppSmith 3
    ./run.sh            # macOS, Linux or WSL
    ./run.sh --public   # public URL via cloudflared, while your computer is on
Needs git, gh, python3, node. Open http://localhost:8000 and paste the printed APP TOKEN.

Anyone with the token can run commands on your computer. Do not share it.

The model is tiny and only knows: counter, clicker, todo list, dice roller, in a few colors.
Example: "make a blue counter".

Web cloud builds: Settings > Pages > Source: GitHub Actions, then Settings > Environments >
github-pages > allow branch appsmith-ai.
