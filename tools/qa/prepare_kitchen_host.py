"""Prepare an expendable GitHub macOS checkout for simulator-only hosted tests."""
import os
from pathlib import Path
import shutil

if os.getenv("GITHUB_ACTIONS") != "true" or os.getenv("GITHUB_REF") != "refs/heads/local/ai-provider":
    raise SystemExit("Isolated test checkout required")
project = Path("project.yml")
s = project.read_text()
assert s.count("\nschemes:\n") == 1 and "NeYesemKitchenTests" not in s
assert not Path("App/Resources/GoogleService-Info.plist").exists()
s = s.replace("\nschemes:\n", """
  NeYesemKitchenTests:
    type: bundle.unit-test
    platform: iOS
    sources:
      - path: tools/qa/KitchenHostTests.swift
    dependencies:
      - target: NeYesem
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.neyesem.app.kitchenqa
        GENERATE_INFOPLIST_FILE: YES
        TEST_HOST: "$(BUILT_PRODUCTS_DIR)/NeYesem.app/NeYesem"
        BUNDLE_LOADER: "$(TEST_HOST)"
schemes:
""")
s = s.replace("NeYesemUITests: [test]", "NeYesemKitchenTests: [test]").replace("- NeYesemUITests\n", "- NeYesemKitchenTests\n")
assert "- NeYesemKitchenTests\n" in s
shutil.copyfile("tools/qa/KitchenHostProbe.swift", "App/Sources/KitchenHostProbe.swift")
project.write_text(s)
