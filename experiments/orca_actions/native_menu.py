"""Read only. Recognize the tested, unwrapped English single-question layouts."""
from dataclasses import dataclass
import re


@dataclass(frozen=True)
class Menu:
    question: str
    options: tuple
    cursor: int


def parse(client, frame):
    if frame.get("source") != "screen" or frame.get("status") != "running" or frame.get("draft"):
        return None
    lines = [line.strip() for line in frame["tail"] if line.strip()]
    if len(lines) < 6:
        return None
    if client == "codex":
        if lines.pop() != "tab to add notes | enter to submit answer | esc to interrupt":
            return None
        if not re.fullmatch(r"\d\. None of the above +Optionally, add details in notes \(tab\)", lines[-1]):
            return None
        start = "Question 1/1 (1 unanswered)"
        marker = "› "
    elif client == "claude":
        if lines.pop() != "Enter to select · ↑/↓ to navigate · Esc to cancel":
            return None
        if not re.fullmatch(r"\d\. Chat about this", lines.pop()) or set(lines.pop()) != {"─"}:
            return None
        if not re.fullmatch(r"\d\. Type something\.", lines[-1]):
            return None
        start = next((line for line in reversed(lines) if line.startswith("☐ ")), None)
        marker = "❯ "
    elif client == "opencode":
        if lines[-1] != "┃" or lines[-2] != "┃  ↑↓ select  enter submit  esc dismiss":
            return None
        lines = [x[1:].strip() if x.startswith("┃") else x for x in lines[:-2] if x != "┃"]
        if not lines or not re.fullmatch(r"\d\. Type your own answer", lines[-1]):
            return None
        start = next((line for line in reversed(lines) if line.startswith("▣ ")), None)
        marker = None
    else:
        return None
    end = int(lines.pop()[0])
    if start not in lines:
        return None
    rows = lines[len(lines) - lines[::-1].index(start):]
    if not rows or end < 3:
        return None
    question = rows.pop(0)
    options = []
    cursor = -1
    for i in range(1, end):
        if not rows:
            return None
        line = rows.pop(0)
        if marker and line.startswith(marker):
            if cursor >= 0:
                return None
            cursor = i - 1
            line = line[len(marker):]
        if not line.startswith(f"{i}. "):
            return None
        label = line[3:]
        if client == "codex":
            parts = re.split(r"  +", label, maxsplit=1)
            if len(parts) != 2:
                return None
            label, detail = parts
        elif rows:
            detail = rows.pop(0)
        else:
            return None
        if not label or not detail or label.startswith("[") or "✓" in label:
            return None
        options.append((label, detail))
    if rows or (marker and cursor < 0) or len(set(x[0] for x in options)) != len(options):
        return None
    return Menu(question, tuple(options), cursor)
