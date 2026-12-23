// The middle of the pixel look's finish, shared by the companion's (rig3d_finish.gdshader) and the player's
// (rig3d_person_pixel.gdshader): the same rules, in the same order, as `clean` in tools/rig3d/bake_pals.py. It's a piece of
// a fragment function, not a function (81-long arrays would be copied in and out). It needs a 9x9 window round our pixel:
//   idx, far, on   each pixel's tone, how far it is, and whether there's anything there (up to four pixels away)
//   side, W, MID   the four neighbours, the window's width, its middle
//   tone[]         .a over 0.5: this tone may join its neighbours
// It gives two (what's solid, within 2 pixels), idx2 and far2 (their tones and depths), and idx3 with its cell (the final
// tones of our pixel and the four round it).
	// a lone pixel goes (within 3 pixels of ours: `one` is who is left)
	bool one[81];
	for (int i = 0; i < 81; i++) {
		int reach = abs(i % W - 4) + abs(i / W - 4);
		one[i] = false;
		if (reach <= 3 && on[i]) {
			one[i] = on[i - W] || on[i + W] || on[i - 1] || on[i + 1];
		}
	}

	// a closed hole fills (within 2)
	bool two[81];
	int idx2[81];
	float far2[81];
	for (int i = 0; i < 81; i++) {
		int reach = abs(i % W - 4) + abs(i / W - 4);
		two[i] = false;
		idx2[i] = idx[i];
		far2[i] = far[i];
		if (reach <= 2) {
			two[i] = one[i];
			if (!one[i] && one[i - W] && one[i + W] && one[i - 1] && one[i + 1]) {
				two[i] = true;
				int most = 0;
				float sum = 0.0;
				for (int a = 0; a < 4; a++) {
					int t = idx[i + side[a]];
					int n = 0;
					for (int b = 0; b < 4; b++) {
						n += idx[i + side[b]] == t ? 1 : 0;
					}
					if (n > most || (n == most && t < idx2[i])) {
						most = n;
						idx2[i] = t;
					}
					sum += far[i + side[a]];
				}
				far2[i] = sum / 4.0;
			}
		}
	}

	// a pixel unlike all its neighbours joins them (ours and the four round it)
	int idx3[5];
	int cell[5] = int[](MID, MID - W, MID + W, MID - 1, MID + 1);
	for (int c = 0; c < 5; c++) {
		int i = cell[c];
		idx3[c] = idx2[i];
		if (two[i] && tone[idx2[i]].a > 0.5) {
			int solid = 0;
			bool same = false;
			for (int a = 0; a < 4; a++) {
				int j = i + side[a];
				if (two[j]) {
					solid++;
					same = same || idx2[j] == idx2[i];
				}
			}
			if (!same && solid >= 3) {
				int most = 0;
				int join = idx2[i];
				for (int a = 0; a < 4; a++) {
					int j = i + side[a];
					if (two[j]) {
						int n = 0;
						for (int b = 0; b < 4; b++) {
							n += (two[i + side[b]] && idx2[i + side[b]] == idx2[j]) ? 1 : 0;
						}
						if (n > most || (n == most && idx2[j] < join)) {
							most = n;
							join = idx2[j];
						}
					}
				}
				idx3[c] = join;
			}
		}
	}
