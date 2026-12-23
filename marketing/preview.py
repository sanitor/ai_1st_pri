"""Build the bilingual homepage and open the local copy review."""
import runpy
import sys
import webbrowser
from pathlib import Path

here=Path(__file__).resolve().parent
sys.path.insert(0,str(here/'site'))
runpy.run_path(str(here/'site/build.py'))
webbrowser.open((here/'review.html').as_uri())
