# his-words

## Adding images

Prepare photos before adding them to `his-words/Assets.xcassets`. Straight-from-iPhone
photos are much larger than the app needs, can be stored sideways with a rotation tag,
and carry HDR data, which have caused cropping, memory and lock-screen artwork problems.

Target for every image:

- **JPEG**, not PNG (PNG photos are 5–10× larger)
- **At most 2400 px** on the longest side (the full-screen player needs about 1300×2800)
- **sRGB** color, no HDR
- **Named after the image set**, e.g. `ambience-ocean-waves.jpg`

### From the Photos app (recommended)

Select the photo, then **File › Export › Export 1 Photo…** with:

- Photo Kind: **JPEG**, Quality: **High**
- Color Profile: **sRGB**
- Size: **Custom**, Max **2400** pixels, Width & Height

Exporting also writes the rotation into the pixels, so the image is never sideways.

### From a file in Finder

Open the file in **Preview**, then:

1. **Tools › Adjust Size…**: set the larger of width/height to **2400** pixels
   (with *Scale proportionally* checked). Skip if it's already smaller.
2. **File › Export…**: Format **JPEG**, quality slider around 85%.

Preview doesn't offer an sRGB option on export, so for iPhone photos the Photos route
above is the safer one.

### Then

Drag the exported file into the image set in Xcode, replacing the old one, and check the
image on the Home screen, the scene list and the full-screen player.
