import numpy as np
from PIL import Image
import os

IMG_WIDTH = 128
IMG_HEIGHT = 128
DATA_WIDTH = 24
FRACTION_BITS = 16
SCALE = 1 << FRACTION_BITS

INPUT_FILE = r"/home/thaituroblox/Desktop/AI-Accelerator-FBGA/FPGA_Test/image_transfer/input/img.png"
OUTPUT_DIR = "image_transfer/output"

os.makedirs(OUTPUT_DIR, exist_ok=True)

img = Image.open(INPUT_FILE).convert("RGB")

img = img.resize(
    (IMG_WIDTH, IMG_HEIGHT),
    Image.Resampling.LANCZOS
)

rgb = np.asarray(img, dtype=np.float64)

rgb_normalized = rgb / 255.0

q816 = np.rint(rgb_normalized * SCALE).astype(np.int32)

q816_24 = q816 & 0xFFFFFF

data = q816_24.reshape(-1)

data_bytes = np.empty((data.size, 3), dtype=np.uint8)
data_bytes[:, 0] = data & 0xFF
data_bytes[:, 1] = (data >> 8) & 0xFF
data_bytes[:, 2] = (data >> 16) & 0xFF

data_bytes.tofile(
    f"{OUTPUT_DIR}/image_rgb_q816.bin"
)

with open(
    f"{OUTPUT_DIR}/image_rgb_q816.hex", "w"
) as f:
    for value in data:
        f.write(f"{value:06X}\n")

img.save(
    f"{OUTPUT_DIR}/image_128x128.png"
)

with open(
    f"{OUTPUT_DIR}/image_info.txt", "w"
) as f:
    f.write(f"Width: {IMG_WIDTH}\n")
    f.write(f"Height: {IMG_HEIGHT}\n")
    f.write("Channels: 3\n")
    f.write("Channel order: RGB\n")
    f.write("Format: Signed Q8.16\n")
    f.write("Data width: 24 bits\n")
    f.write("Storage: Little-endian, 3 bytes/value\n")
    f.write(f"Total values: {data.size}\n")
    f.write(f"Total bytes: {data_bytes.nbytes}\n")

print("========== IMAGE INFORMATION ==========")
print("Resolution :", IMG_WIDTH, "x", IMG_HEIGHT)
print("Channels   : 3 (RGB)")
print("Format     : Signed Q8.16")
print("Values     :", data.size)
print("Size       :", data_bytes.nbytes, "bytes")

print("\nFirst pixel:")
for i, name in enumerate(["R", "G", "B"]):
    print(f"{name}: {data[i]:06X}")

print("\nFirst 12 values:")
print([f"{v:06X}" for v in data[:12]])

print("\nConversion completed!")