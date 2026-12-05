"""Serves the site from the repository, laid out as the site workflow lays it out.

It listens on http://localhost:8000, or on the port given as the argument.

The page, fonts and pictures come straight from site/ and the backdrop from game/, so an edit shows on
reload with nothing to copy. The game comes from build/site/spill, where the Web export goes. Without
an export, the play button finds nothing.

The web build uses threads, so the browser only starts it on a page that sends
Cross-Origin-Opener-Policy and Cross-Origin-Embedder-Policy, as site/vercel.json does. A plain
`python3 -m http.server` leaves them out, and the game stops on a SharedArrayBuffer error.
"""

import http.server
import pathlib
import sys
from functools import partial

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = ROOT / "site"
# Paths the site workflow copies from outside site/, by their path on the site.
ELSEWHERE = {
    "/backdrop.png": ROOT / "game" / "backdrop.png",
    "/spill": ROOT / "build" / "site" / "spill",
}


class Handler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path: str) -> str:
        served = pathlib.Path(super().translate_path(path))
        relative = "/" + served.relative_to(SITE).as_posix()
        for prefix, source in ELSEWHERE.items():
            if relative == prefix or relative.startswith(prefix + "/"):
                return str(source) + relative[len(prefix):]
        return str(served)

    def end_headers(self) -> None:
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()


# An optional port, so a second copy can run beside one already on 8000.
http.server.test(partial(Handler, directory=str(SITE)), port=int(sys.argv[1]) if len(sys.argv) > 1 else 8000)
