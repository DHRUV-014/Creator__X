"""
Sentiment Analysis Router — /sentiment
=======================================
Exposes the full NLP pipeline as proper REST endpoints so the Flutter
frontend (and dashboard) can call them instead of importing backend modules.

Endpoints:
  POST /sentiment/analyze   — analyze a YouTube channel by channel_id
  GET  /sentiment/{creator_id} — get latest stored sentiment for a creator
"""
import logging
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/sentiment", tags=["sentiment"])


class AnalyzeRequest(BaseModel):
    channel_id: str
    max_comments: int = 20
    # Optional: run the NLP model on these comments directly instead of
    # fetching from YouTube (useful for demos / when no YOUTUBE_API_KEY is set).
    comments: list[str] | None = None


# Sample comments used when YouTube data is unavailable (dummy API key) so the
# real RoBERTa model still runs and the pipeline can be demonstrated end-to-end.
DEMO_COMMENTS = [
    "This creator is absolutely amazing, best content on the platform!",
    "Love every single video, keep up the incredible work!",
    "Honestly the quality dropped a lot lately, kind of disappointed.",
    "Not sure how I feel about this one, it was okay I guess.",
    "Subscribed instantly, this is gold. So underrated!",
    "Worst video yet, total waste of my time.",
    "The editing and explanations are top tier, learned so much.",
    "Meh. Nothing special here, seen better.",
    "You deserve way more subscribers, this helped me a ton!",
    "Pure genius content, I watch every upload twice.",
]


@router.post("/analyze")
async def analyze_channel(req: AnalyzeRequest):
    """
    Full pipeline:
      1. Fetch YouTube channel metrics (subscribers, tier)
      2. Fetch recent comments from the channel
      3. Run the RoBERTa NLP model to compute sentiment modifier BPS
      4. Compute engagement score and creator rank score
      5. Return the full breakdown

    This is the endpoint the Flutter frontend and Streamlit dashboard should call.
    """
    from app.services.youtube import YouTubeService
    from app.tasks.sentiment_tasks import fetch_youtube_comments
    from app.services.sentiment import compute_modifier, compute_engagement_score, creator_rank_score, sentiment_pipeline

    # --- Guard: make sure the model loaded properly ---
    if sentiment_pipeline is None:
        raise HTTPException(
            status_code=503,
            detail=(
                "Sentiment model is not loaded. This is due to PyTorch safety compliance checks. "
                "Verify that app/services/sentiment.py is using use_safetensors=True."
            )
        )

    # 1. Fetch YouTube channel metrics (falls back to demo data if the
    #    YouTube API is unavailable, e.g. no real YOUTUBE_API_KEY configured).
    demo_mode = False
    try:
        metrics = await YouTubeService.get_channel_metrics(req.channel_id)
    except Exception as e:
        logger.warning(f"YouTube metrics unavailable for {req.channel_id} ({e}); using demo metrics.")
        demo_mode = True
        metrics = {
            "channel_id": req.channel_id,
            "channel_name": "Demo Channel",
            "subscribers": 250_000,
            "tier": 1,
            "base_price_usdc": 5,
            "k_value": 5,
        }

    # 2. Get comments: explicit ones from the request, else YouTube, else demo set.
    if req.comments:
        comments = req.comments
    else:
        try:
            comments = await fetch_youtube_comments(req.channel_id, max_results=req.max_comments)
        except Exception as e:
            logger.warning(f"YouTube comments unavailable ({e}); using demo comments.")
            comments = []
        if not comments:
            demo_mode = True
            comments = DEMO_COMMENTS[: max(5, req.max_comments)]

    # 3. Run NLP
    modifier_bps = compute_modifier(comments)
    modifier_float = modifier_bps / 10000.0

    # 4. Compute supporting scores
    engagement = compute_engagement_score(metrics)
    mock_creator = {
        "ai_modifier_bps": modifier_bps,
        "engagement_score": engagement,
        "days_since_last_upload": 7,  # placeholder — would read from YT API in production
        "subscriber_count": metrics.get("subscribers", 0)
    }
    rank = creator_rank_score(mock_creator)

    # 5. Determine signal quality
    if modifier_bps == 10000 and len(comments) < 5:
        signal = "insufficient_data"
        signal_label = "Not enough opinionated comments (need ≥5)"
    elif modifier_float > 1.0:
        signal = "positive"
        signal_label = f"Bullish sentiment detected ({modifier_float:.3f}×)"
    elif modifier_float < 1.0:
        signal = "negative"
        signal_label = f"Bearish sentiment detected ({modifier_float:.3f}×)"
    else:
        signal = "neutral"
        signal_label = "Neutral — no strong opinion signal"

    return {
        "demo_mode": demo_mode,
        "channel": {
            "id": req.channel_id,
            "name": metrics.get("channel_name", ""),
            "subscribers": metrics.get("subscribers", 0),
            "tier": metrics.get("tier", 0),
            "tier_name": ["Micro", "Mid", "Star"][metrics.get("tier", 0)],
            "base_price_usdc": metrics.get("base_price_usdc", 0),
            "k_value": metrics.get("k_value", 0),
        },
        "comments": {
            "fetched": len(comments),
            "sample": comments[:5],  # return first 5 as a preview
        },
        "sentiment": {
            "modifier_bps": modifier_bps,
            "modifier_float": round(modifier_float, 4),
            "signal": signal,
            "signal_label": signal_label,
        },
        "scores": {
            "engagement": round(engagement, 4),
            "creator_rank": round(rank, 4),
        }
    }


@router.get("/model/status")
async def model_status():
    """
    Checks if the HuggingFace sentiment model loaded correctly.
    Returns diagnostic info including the detected Python version.
    """
    import sys
    from app.services.sentiment import sentiment_pipeline

    py_version = sys.version
    model_ok = sentiment_pipeline is not None

    return {
        "model_loaded": model_ok,
        "python_version": py_version,
        "model_name": "cardiffnlp/twitter-roberta-base-sentiment-latest",
        "warning": (
            None if model_ok else
            "Model failed to load due to torch.load security restrictions. "
            "Ensure use_safetensors=True is passed or upgrade torch to >= 2.6.0."
        )
    }
