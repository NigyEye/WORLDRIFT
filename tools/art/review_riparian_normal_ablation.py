"""Diagnostic only: disable baked soil normal maps without modifying artifacts."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import review_riparian_support_export as review

if __name__=='__main__':
    review.OUT=review.OUT/'baked_v1'
    review.DETAIL=True
    review.NORMALS_OFF=True
    review.main()
