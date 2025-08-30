import sys

def main() -> None:
    filename = "beer4.pcm" if len(sys.argv) < 2 else sys.argv[1]
    with open(filename, "rb") as beer, open("data.h", "w") as data:
        data.write("#include <avr/pgmspace.h>\n")
        data.write(f"// Generated from {filename}\n")
        data.write("const unsigned char data[] PROGMEM = {\n\t")
        byte = beer.read(1)
        count = 0
        while byte:
            data.write(f"0x{byte.hex()}, ")
            count += 1
            if count % 12 == 0:  # optional line wrapping
                data.write("\n\t")
            byte = beer.read(1)
        while count & 256 != 0:
        	data.write(f"0x00, ")
        	count += 1
        data.write("};\n")
        
        data.write("const unsigned char dummy[] PROGMEM = { ")
        for i in range(256):
        	data.write("0x00,")
        data.write(" };")

if __name__ == "__main__":
    main()

