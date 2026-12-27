"""
CLIP-based visual similarity for Rajja3ni's lost-and-found matching —
the Django-side counterpart to the two Colab notebooks already built
(image-to-image search, text-to-image search).

IMPORTANT — NOT TESTED IN THIS DELIVERY: unlike every other piece of this
backend, this file could not be run end-to-end here. The sandbox this was
written in has only a few GB of free disk (PyTorch's dependency chain
needs more) and no access to download.pytorch.org or huggingface.co
(both required to fetch torch/the CLIP weights) — only a fixed allowlist
of package-index domains is reachable. The code below follows the
standard, documented `transformers` CLIP API correctly, but you must
verify it runs in your own environment (which already has internet
access, per your Colab work). See the README section this feature adds
for exact verification steps.

Design decisions, matching what was already decided for this project:
- MySQL + JSON-stored embeddings + numpy cosine similarity (not
  pgvector/FAISS) — fine at this project's scale, flagged for later.
- openai/clip-vit-base-patch32 by default. Your own notes flag that CLIP
  performs best in English and suggest M-CLIP as a multilingual
  alternative for French/Arabic text queries — swap MODEL_NAME below to
  an M-CLIP checkpoint if you want text-to-image search to work well in
  French; image-to-image search is unaffected either way since it never
  involves language.
"""

import numpy as np

MODEL_NAME = "openai/clip-vit-base-patch32"

# Loaded lazily on first use (not at import time) so that plain
# `manage.py` commands that never touch CLIP — migrate, runserver,
# createsuperuser, etc. — don't pay the cost of loading a ~600MB model
# just because this module got imported somewhere.
_model = None
_processor = None


def _get_model_and_processor():
    global _model, _processor
    if _model is None:
        import torch
        from transformers import CLIPModel, CLIPProcessor

        _model = CLIPModel.from_pretrained(MODEL_NAME)
        _processor = CLIPProcessor.from_pretrained(MODEL_NAME)
        _model.eval()
    return _model, _processor


def _normalized_list(features, model):
    """L2-normalizes a (1, projection_dim) tensor and returns it as a plain
    list. Also checks the size: a wrong-sized vector (e.g. a pre-projection
    one) would silently make every similarity score meaningless, so it
    fails loudly instead."""
    expected = model.config.projection_dim
    if features.shape[-1] != expected:
        raise ValueError(
            f"CLIP embedding has size {features.shape[-1]}, expected {expected}. "
            "The transformers version may have changed what the model returns."
        )
    features = features / features.norm(p=2, dim=-1, keepdim=True)
    return features[0].tolist()


def compute_image_embedding(pil_image):
    """
    pil_image: a PIL.Image (e.g. Image.open(uploaded_file)).
    Returns a plain Python list of floats (JSON-serializable), L2-normalized
    so that a dot product with another normalized vector IS the cosine
    similarity directly — no need to divide by norms at search time.

    Deliberately NOT model.get_image_features(): recent transformers
    versions return a BaseModelOutputWithPooling object from it instead
    of a tensor (that broke the first real run). Calling the vision tower
    and the projection layer directly is exactly what the old
    get_image_features did internally, and works on old and new versions.
    """
    import torch

    model, processor = _get_model_and_processor()
    inputs = processor(images=pil_image.convert("RGB"), return_tensors="pt")

    with torch.no_grad():
        vision_outputs = model.vision_model(pixel_values=inputs["pixel_values"])
        features = model.visual_projection(vision_outputs.pooler_output)

    return _normalized_list(features, model)


def compute_text_embedding(text):
    """
    Same idea as compute_image_embedding, but for a text query — this is
    what your text-to-image Colab notebook does, matching a typed
    description against item photos instead of photo-to-photo.
    Same reasoning as above for not using get_text_features().
    """
    import torch

    model, processor = _get_model_and_processor()
    inputs = processor(text=[text], return_tensors="pt", padding=True, truncation=True)

    with torch.no_grad():
        text_outputs = model.text_model(
            input_ids=inputs["input_ids"],
            attention_mask=inputs["attention_mask"],
        )
        features = model.text_projection(text_outputs.pooler_output)

    return _normalized_list(features, model)


def cosine_similarity(vec_a, vec_b):
    """Both vectors are assumed already L2-normalized (see above), so
    this is just a dot product — kept as a named function for clarity
    at call sites rather than inlining np.dot everywhere."""
    return float(np.dot(np.array(vec_a), np.array(vec_b)))
