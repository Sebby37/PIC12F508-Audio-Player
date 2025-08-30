#!/bin/bash
# This takes an input .WAV file and converts it to a 4-bit quantized PCM file
# that can then either be played with play.py or converted to a .h file for
# eeprom writing with generate_h.py. Also partially written with chatgpt.
import os
import sys
import wave
import random

def main() -> None:
    if len(sys.argv) < 2:
        print("Usage: convert.py <audio_file> <gain (optional)>")
        exit(1)
    
    infile_name = sys.argv[1].split("\\")[-1]
    gain_multiplier = float(sys.argv[2]) if len(sys.argv) > 2 else 0.75
    base_name = os.path.splitext(infile_name)[0]
    
    lowpass = "lowpass 3500"
    vol = f"vol {gain_multiplier}" if gain_multiplier != 1 else ""
    
    # Step 1: Convert to 8-bit unsigned WAV with sox
    wav8_name = f"{base_name}8.wav"
    os.system(f"sox {infile_name} -r 12500 -c 1 -b 8 -e unsigned-integer {wav8_name} {vol} {lowpass}")
    
    # Step 2: Load 8-bit WAV, downconvert to 4-bit, pack 2 samples per byte
    with wave.open(wav8_name, 'rb') as wav_in:
        assert wav_in.getsampwidth() == 1, "Expected 8-bit samples"
        assert wav_in.getnchannels() == 1, "Expected mono audio"
        
        n_frames = wav_in.getnframes()
        frames = wav_in.readframes(n_frames)
        
        # Convert each 8-bit unsigned sample (0-255) to 4-bit unsigned (0-15)
        samples_4bit = [(sample >> 4) & 0x0F for sample in frames]
        #samples_4bit = [((sample + random.randint(-1,1)) >> 4) & 0x0F for sample in frames]
        
        # Pack two 4-bit samples into one byte (high nibble first)
        packed_bytes = bytearray()
        for i in range(0, len(samples_4bit), 2):
            high_nibble = samples_4bit[i]
            low_nibble = samples_4bit[i+1] if (i+1) < len(samples_4bit) else 0
            #packed_bytes.append((high_nibble << 4) | low_nibble)
            packed_bytes.append((low_nibble << 4) | high_nibble) # With an order of 2,1 4,3 ... for the samples (which it kinda is)
    
    # Write the packed 4-bit raw data
    out_raw_name = f"{base_name}4.pcm"
    with open(out_raw_name, "wb") as f_out:
        f_out.write(packed_bytes)
    os.remove(wav8_name)
    
    print(f"4-bit packed raw audio saved to: {out_raw_name}")

if __name__ == "__main__":
    try: main()
    except Exception as e:
        print(e)
        input()
