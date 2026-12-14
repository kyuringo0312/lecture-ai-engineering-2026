"""第8回 宿題（実装）で足した「出典のページ」のルールのテスト。LLM は呼ばない。"""

import pytest

from app.gate import check_answer, cited_pages


@pytest.mark.parametrize("text, pages", [
    ("固定します（第2回・PDF p.52）", {(2, 52)}),
    ("固定します（第2回・PDF p.51, p.52）", {(2, 51), (2, 52)}),
    ("固定します（第2回・PDF p.51、52）", {(2, 51), (2, 52)}),
    ("固定します（第2回・PDF p.51, PDF p.52）", {(2, 51), (2, 52)}),
    ("範囲（第2回・PDF p.51-53）", {(2, 51), (2, 52), (2, 53)}),
    ("2つの回（第2回・PDF p.51、第3回・PDF p.13）", {(2, 51), (3, 13)}),
    ("第2回・PDF p.51、2つの方法があります", {(2, 51)}),
    ("出典なし", set()),
])
def test_cited_pages(text, pages):
    assert cited_pages(text) == pages


def test_page_that_was_not_retrieved_fails():
    retrieved = {(2, 51), (2, 52)}
    ok = check_answer("固定します（第2回・PDF p.51, p.52）", ["search_materials"], [], 2, retrieved)
    ng = check_answer("固定します（第2回・PDF p.52, p.99）", ["search_materials"], [], 2, retrieved)
    assert all(ok.values())
    assert [k for k, v in ng.items() if not v] == ["cited_pages_retrieved"]
