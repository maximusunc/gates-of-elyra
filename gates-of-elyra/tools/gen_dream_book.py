#!/usr/bin/env python3
"""Bake the Dream-book's pictures (tools/pixelart/dream_book.py) into assets/sprites/dream_book.png: the journal's page of pressed flowers.
Requires Pillow (tools-only). Run from anywhere: python3 gates-of-elyra/tools/gen_dream_book.py"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))

import dream_book as art  # noqa: E402

if __name__ == "__main__":
    art.dream_book_atlas().save(os.path.join(HERE, "..", "assets", "sprites", "dream_book.png"), optimize=True)
    print("wrote assets/sprites/dream_book.png")
