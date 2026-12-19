#!/usr/bin/env python3
"""Copy only Brave's Reddit session into Vox's private, read-only cookie jar.

Equivalent to `import_brave_session.py --site reddit`; see that tool.
"""

from import_brave_session import SITES, copy_site_database, main, site_cookie_lines


def reddit_cookie_lines(cookies):
    return ['# Netscape HTTP Cookie File', *site_cookie_lines(cookies, SITES['reddit']['domains'])]


def copy_reddit_database(source, destination):
    copy_site_database(source, destination, SITES['reddit']['domains'])


if __name__ == '__main__':
    main(['reddit'])
