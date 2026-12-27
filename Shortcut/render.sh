set -eu
swiftc -module-cache-path "$TMPDIR/dots-swift-cache" ../Airdopes.swift Render.swift -o render
./render
ffmpeg -v error -y -framerate 20 -i frames/%03d.png -filter_complex 'split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle' -loop 0 Airdopes.gif
ls -lh Airdopes.gif
