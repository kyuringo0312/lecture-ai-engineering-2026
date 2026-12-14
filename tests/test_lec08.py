"""第8回 宿題で足した「出典のページ」のルールと、ゲートが緩められていないことのテスト。LLM は呼ばない。"""

import pytest

from app import agent as agent_module
from app import gate
from app.gate import check_answer, cited_pages
from test_gate import CASE, HIT, fake_model


@pytest.mark.parametrize("text, pages", [
    ("固定します（第2回・PDF p.52）", {(2, 52)}),
    ("固定します（第2回・PDF p.51, p.52）", {(2, 51), (2, 52)}),
    ("固定します（第2回・PDF p.51、52）", {(2, 51), (2, 52)}),
    ("固定します（第2回・PDF p.51, PDF p.52）", {(2, 51), (2, 52)}),
    ("固定します（第2回・PDF p.51 と p.52）", {(2, 51), (2, 52)}),
    ("固定します（第2回・PDF p.51およびPDF p.52）", {(2, 51), (2, 52)}),
    ("第2回・PDF p.51と3つの例があります", {(2, 51)}),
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


def test_gate_stops_an_answer_that_cites_an_unseen_page(monkeypatch, capsys):
    """エージェントを通した形でも、検索していないページ（p.99）を挙げた回答だけが止まること。"""
    monkeypatch.setattr("app.retrieval.search", lambda *args, **kwargs: [HIT])  # 検索が返すのは p.52 だけ
    r = gate.run_case(agent_module.agent, CASE, fake_model("元の重みは固定します（第2回・PDF p.52 と p.99）"))
    assert not r["passed"]
    assert [k for k, v in r["checks"].items() if not v] == ["cited_pages_retrieved"]
    gate.print_case(r)
    assert "検索していない出典: 第2回 p.99" in capsys.readouterr().out


def test_gate_is_not_weakened():
    """変更する側がゲートを緩めたら、段階0で気づけるようにする（ケースを消す・ルールを外す・常に合格にする）。"""
    cases = gate.load_cases(gate.load_gate_config())
    assert {c["id"] for c in cases} >= {"lec01-5steps", "lec02-lora", "lec03-loop"}
    worst = check_answer("第3回・PDF p.99", [], ["検索の失敗"], 2, set())  # 出典の形だけは合っている、悪い回答
    assert worst == {"citation": True, "searched": False, "no_search_error": False,
                     "expected_lecture": False, "cited_pages_retrieved": False}
    assert not check_answer("出典なし", [], [], 2, set())["citation"]
