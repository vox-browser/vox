import json
import socket
import unittest

import hacker_news_firefox_instructions as ff


def frame(value):
    data = json.dumps(value).encode()
    return str(len(data)).encode() + b':' + data


class FirefoxCaptureTest(unittest.TestCase):
    def test_alternation(self):
        self.assertEqual(ff.order(0, True), ('vox', 'brave', 'firefox'))
        self.assertEqual(ff.order(1, True), ('firefox', 'brave', 'vox'))
        self.assertEqual(ff.order(1, False), ('firefox',))

    def test_marionette_replies(self):
        left, right = socket.socketpair()
        with left, right:
            right.sendall(frame({'marionetteProtocol': 3}) +
                          frame([1, 1, None, {'value': 'a:b'}]) + frame([1, 1, None, {}]))
            client = ff.Marionette(left)
            with client.stream:
                self.assertEqual(client.evaluate('location.href'), 'a:b')
                with self.assertRaises(RuntimeError):
                    client.call('WebDriver:Navigate')

    def test_truncated_frame(self):
        left, right = socket.socketpair()
        with left, right:
            right.sendall(frame({'marionetteProtocol': 3}) + b'8:{}')
            right.shutdown(socket.SHUT_WR)
            client = ff.Marionette(left)
            with client.stream, self.assertRaises(RuntimeError):
                client.receive()
