# Evidence

> **Public showcase note:** this repository is a curated copy of a private working repository. Evidence tables
> reference raw command-output files (`*.txt`) that stay private. Sanitized screenshots are included: each phase
> folder has a `SCREENSHOTS.md` index, and the investigation reports in [docs/cases/](../docs/cases/README.md) embed their own.

Test and verification reports go here as Markdown. Raw logs, PCAPs and screenshots containing identifiers
stay **outside** Git; reference them by name and hash instead.

## Report format

```text
test_id:            SF-<phase>-<nnn>
timestamp_utc:      YYYY-MM-DDTHH:MM:SSZ
git_commit:         <short sha>
components:         name + version for each component involved
environment:        host / VM / cloud, work profile
source_class:       real telemetry | lab-generated | public dataset
precondition:       what had to be true before the test
expected:           what should happen
observed:           what actually happened (sanitized excerpt)
status:             PASS | FAIL | BLOCKED | NOT RUN
evidence_refs:      file names / hashes / screenshot names
limitations:        what this test does not prove
rollback_status:    not needed | done | pending
```
