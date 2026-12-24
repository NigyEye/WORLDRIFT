"""Compare baked-v1 GLB against unchanged original, using the shared review gate."""
from pathlib import Path
import sys
import argparse
sys.path.insert(0,str(Path(__file__).parent))
import review_riparian_support_export as review

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--variant',choices=['baked_v1','baked_v2','baked_v3_2k_8s'],default='baked_v1')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    review.OUT=review.OUT/args.variant
    review.main()
