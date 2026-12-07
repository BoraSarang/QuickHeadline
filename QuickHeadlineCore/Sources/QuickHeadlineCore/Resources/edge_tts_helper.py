#!/usr/bin/env python3
"""Edge TTS 한 문장을 미디어와 단어 타이밍으로 한 번에 저장한다.

Swift 쪽 `EdgeTTSClient`가 번들 스크립트를 이 인터프리터로 실행한다.
WordBoundary offset/duration 단위는 100ns(1e-7s)다.
"""
import argparse
import asyncio
import json
import sys

import edge_tts


async def synthesize(args: argparse.Namespace) -> int:
    cues = []
    # 기본값은 SentenceBoundary라 단어 cue가 하나도 오지 않는다.
    communicate = edge_tts.Communicate(
        args.text, args.voice, rate=args.rate, boundary="WordBoundary"
    )
    with open(args.media, "wb") as media:
        async for chunk in communicate.stream():
            kind = chunk.get("type")
            if kind == "audio":
                media.write(chunk["data"])
            elif kind == "WordBoundary":
                start = chunk["offset"] / 1e7
                end = (chunk["offset"] + chunk["duration"]) / 1e7
                cues.append({
                    "start": round(start, 4),
                    "end": round(end, 4),
                    "text": chunk["text"],
                })
    with open(args.timing, "w", encoding="utf-8") as timing:
        json.dump({"cues": cues}, timing, ensure_ascii=False)
    return len(cues)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--text", required=True)
    parser.add_argument("--voice", required=True)
    parser.add_argument("--rate", default="+0%")
    parser.add_argument("--media", required=True)
    parser.add_argument("--timing", required=True)
    try:
        count = asyncio.run(synthesize(parser.parse_args()))
    except Exception as error:  # noqa: BLE001 - 실패 사유를 그대로 CLI에 넘긴다.
        print(str(error), file=sys.stderr)
        return 1
    print(count)
    return 0


if __name__ == "__main__":
    sys.exit(main())
