#!/bin.bash
# I'm gonna be honest this script was mostly written by chatgpt,
# it's not really that important though, it just unpacks the .pcm
# file from 4-bit to 8-bit and plays it through sounddevice
import sounddevice as sd
import numpy as np
import sys

def unpack_4bit(packed_data):
    samples = []
    for b in packed_data:
        samples.append(b & 0x0F)
        samples.append((b >> 4) & 0x0F)
    return samples

def scale_4bit_to_float(samples):
    # Scale from 0-15 to -1.0 to 1.0 float for sounddevice playback
    return np.array(samples) / 7.5 - 1.0  # maps 0..15 to -1..1

def play_4bit_pcm(filename, sample_rate=12500):
    with open(filename, "rb") as f:
        packed = f.read()
    samples_4bit = unpack_4bit(packed)
    float_samples = scale_4bit_to_float(samples_4bit)
    sd.play(float_samples, sample_rate)
    sd.wait()

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: py play.py [audiofile]")
        exit(0)
    play_4bit_pcm(sys.argv[1], sample_rate=12345) # Estimated given the stupid goto delays
