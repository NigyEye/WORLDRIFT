"""Close matched-camera comparison of baked-v1 ground against source."""
from pathlib import Path
import sys
import argparse
sys.path.insert(0,str(Path(__file__).parent))
import review_riparian_support_export as review

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--variant',choices=['baked_v1','baked_v2','baked_pilot_2k_8s','baked_v3_2k_8s','baked_v3_wateruv'],default='baked_v1')
    parser.add_argument('--parts',action='store_true',help='Render the individual delivery GLBs together')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    review.OUT=review.OUT/args.variant
    review.DETAIL=True
    review.USE_PARTS=args.parts
    review.main()
