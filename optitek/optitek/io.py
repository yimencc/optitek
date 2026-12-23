import numpy as np
from skimage.io import imread, imsave

def load_tif():
    raise NotImplementedError()

def dump_tif():
    raise NotImplementedError()

def load_png():
    raise NotImplementedError()

def dump_png():
    raise NotImplementedError()

def _load_core():
    raise NotImplementedError()

def _dump_core():
    raise NotImplementedError()

if __name__ == "__main__":
    print("numpy version info: ", np.__version__)
