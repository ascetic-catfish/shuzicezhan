from __future__ import annotations

from types import SimpleNamespace

from app.services import media_rules


def _asset(path: str, *, kind: str = "image", source: str = "user_upload") -> SimpleNamespace:
    return SimpleNamespace(
        id=f"asset-{kind}-{source}",
        asset_type=kind,
        source_type=source,
        relative_path=f"uploads/{path}",
        sort_order=1,
        created_at=None,
    )


def test_concept_placeholder_is_not_a_displayable_material(tmp_path, monkeypatch):
    monkeypatch.setattr(media_rules.settings, "upload_dir", str(tmp_path))
    (tmp_path / "poster.jpg").write_bytes(b"placeholder")
    exhibit = SimpleNamespace(assets=[_asset("poster.jpg", source="concept_placeholder")], model_asset_id=None)

    assert media_rules.displayable_summary(exhibit) == {
        "ok": False,
        "image_count": 0,
        "has_model": False,
        "missing": True,
    }


def test_model_alone_satisfies_the_gate(tmp_path, monkeypatch):
    monkeypatch.setattr(media_rules.settings, "upload_dir", str(tmp_path))
    (tmp_path / "model.glb").write_bytes(b"glb")
    model = _asset("model.glb", kind="model", source="ai_reconstruction")
    exhibit = SimpleNamespace(assets=[model], model_asset_id=model.id)

    assert media_rules.displayable_summary(exhibit) == {
        "ok": True,
        "image_count": 0,
        "has_model": True,
        "missing": False,
    }


def test_non_glb_model_does_not_satisfy_the_gate(tmp_path, monkeypatch):
    monkeypatch.setattr(media_rules.settings, "upload_dir", str(tmp_path))
    (tmp_path / "model.gltf").write_bytes(b"{}")
    model = _asset("model.gltf", kind="model", source="user_upload")
    exhibit = SimpleNamespace(assets=[model], model_asset_id=model.id)

    assert media_rules.displayable_summary(exhibit)["ok"] is False
