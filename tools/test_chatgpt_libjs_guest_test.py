import unittest

from test_chatgpt_libjs_guest import PROMPT, focused_editor, visible_turn


def element(text, *, y=20, width=30, **attributes):
    return dict(text=text, attributes=attributes,
                rect=dict(x=20, y=y, width=width, height=20))


def audit(**selections):
    return dict(viewport_width=1024, viewport_height=768,
                selections=[dict(name=name, elements=elements)
                            for name, elements in selections.items()])


class GuestAuditTest(unittest.TestCase):
    def test_desktop_message_roles_take_precedence(self):
        self.assertEqual(visible_turn(audit(user=[element(PROMPT)], assistant=[element('hello')])),
                         'message roles')
        self.assertIsNone(visible_turn(audit(user=[element(PROMPT)],
                                             assistant=[element('different')],
                                             paragraphs=[element(PROMPT), element('hello')])))

    def test_mobile_requires_separate_visible_paragraphs_in_order(self):
        self.assertEqual(visible_turn(audit(paragraphs=[element(PROMPT), element('hello')])),
                         'conversation paragraphs')
        for paragraphs in [[element('hello'), element(PROMPT)],
                           [element(PROMPT + 'hello')],
                           [element(PROMPT), element('hello', width=0)],
                           [element(PROMPT), element('hello', y=800)]]:
            with self.subTest(paragraphs=paragraphs):
                self.assertIsNone(visible_turn(audit(paragraphs=paragraphs)))

    def test_reply_must_have_stopped_generating(self):
        turn = dict(paragraphs=[element(PROMPT), element('hello')])
        self.assertIsNone(visible_turn(audit(**turn, stop=[element('Stop')])))
        self.assertIsNotNone(visible_turn(audit(**turn, stop=[element('Stop', width=0)])))

    def test_only_the_visible_focused_editor_is_used(self):
        mobile = element('', id='mobile-composer-prompt')
        snapshot = audit(editor=[element('', id='prompt-textarea', width=0), mobile])
        snapshot['active_element'] = dict(id='mobile-composer-prompt')
        self.assertEqual(focused_editor(snapshot), mobile)
        snapshot['active_element']['id'] = 'prompt-textarea'
        self.assertIsNone(focused_editor(snapshot))


if __name__ == '__main__':
    unittest.main()
