"""Exercise actual SubscriptionStore methods in a temporary executable without Apple services."""
import argparse
from pathlib import Path
import subprocess
import tempfile

source = Path('App/Sources/Features/Premium/SubscriptionStore.swift')
harness = Path('tools/qa/PremiumDecisionHarness.swift')


def assemble(code):
    def region(start, end):
        a = code.index('    ' + start)
        return code[a:code.index('    ' + end, a)]
    actual = ''.join([
        region('func restorePurchases(', '// Re-query StoreKit'),
        region('private func applyBenefits(' if 'private func applyBenefits(' in code else 'private func updateBenefits(', '/// The free trial'),
        region('private func deliver(', 'private func handlePurchased('),
        region('private func isPremiumPlan(', 'private func logUnverified('),
    ])
    # Stand in for the system clock and omit only the os.Logger diagnostic.
    actual = '\n'.join(line for line in actual.splitlines() if 'logger.error(' not in line)
    actual = actual.replace('Date()', 'self.now')
    assert 'case let .verified(transaction)' in actual and 'entitlementRevision' in actual
    assert 'await AppStore.sync()' in actual and 'transaction.finish()' in actual
    tests = harness.read_text(encoding='utf8')
    if 'func refreshAfterManagement(' not in code:
        start = tests.index('        if CommandLine.arguments.contains("--renewal")')
        tests = tests[:start] + tests[tests.index('        let s = Store()',start):]
    return tests.replace('// INSERT_PRODUCTION', actual)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--baseline', help='path to the original SubscriptionStore.swift')
    parser.add_argument('--renewal', action='store_true')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        for path in [args.baseline, source]:
            if not path:
                continue
            old = path != source
            print('Previous decision path' if old else 'Current decision path', flush=True)
            unit = Path(folder, 'Decisions.swift')
            unit.write_text(assemble(Path(path).read_text(encoding='utf8')), encoding='utf8')
            exe = Path(folder, 'PremiumDecisions')
            subprocess.run(['swiftc', '-swift-version', '5', '-parse-as-library', unit, '-o', exe], check=True)
            subprocess.run([exe, *(['--baseline'] if old else ['--renewal'] if args.renewal else [])], check=True, timeout=30)
