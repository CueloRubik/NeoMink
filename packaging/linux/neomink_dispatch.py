#!/usr/bin/env python3
# Installation metadata shared by the Linux installer.
from pathlib import Path
import os
import re
from tempfile import TemporaryDirectory

DISPATCHER = "dispatch"
CURRENT = "current"
INSTALL_RECEIPT = ".neomink-install-v1"
BUNDLE_SCRIPTS = ("NeoMink", "neomink_package.py", "neomink_worker.py")
ICON_SIZES = (32, 48, 64, 128, 256)
ICONS = (("apps", "neomink-app-008"), ("mimetypes", "neomink-project-014"))
VERSION = re.compile(r"[0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9}(?:-[A-Za-z0-9]+(?:[.-][A-Za-z0-9]+)*)?")


def valid_version(value):
    return len(value) <= 80 and VERSION.fullmatch(value) is not None


def managed_link(link, root, *, accept_dispatcher=False):
    if not link.is_symlink():
        if link.exists():
            raise ValueError(f"A different executable already exists at {link}")
        return None
    target = Path(os.path.abspath(link.parent / link.readlink()))
    if accept_dispatcher and target.name == DISPATCHER and target.parent.resolve() == root:
        return root / DISPATCHER
    if (target.name != "NeoMink" or not valid_version(target.parent.name)
            or target.parent.parent.resolve() != root):
        raise ValueError(f"Not a managed NeoMink link: {link}")
    return root / target.parent.name / "NeoMink"


def replace_link(link, target):
    link.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix=".neomink-link-", dir=link.parent) as temp:
        staged = Path(temp) / link.name
        staged.symlink_to(target)
        os.replace(staged, link)
