# Mission 13: Can We Trust the File? (Integrity & Hashing)

**Owner:** Anvesh  |  **Reviewed by:** Ani  |  **Date:** 2026-11-15
**Environment:** Ubuntu 26.04.1 LTS, amd64 (x86_64)

## Question
Can a SHA-256 hash detect that a file was modified, and what can hashing prove or not prove about a file?

## Prediction
I expect the baseline sha256sum -c check to report config.txt: OK while the file is unchanged. After I append a line, I expect the file's SHA-256 to be completely different from the baseline (even a one-line change flips many bits of the digest), and sha256sum -c to report config.txt: FAILED, proving the file was modified. I do not expect the hash to tell me who made the change, only that a change happened.

## Experiment
Record a baseline SHA-256, tamper with the file, and re-check against the baseline.
```
# 1. Create file and baseline hash
$ echo "Approved configuration" > config.txt
$ sha256sum config.txt | tee config.sha256
7e8320091ff5b18af4c4b21db8c2bd0bbbadabe170236c86d98c433886d88dfc  config.txt

# 2. Verify baseline (unchanged file)
$ sha256sum -c config.sha256
config.txt: OK

# 3. Tamper: append a line
$ echo "Unexpected change" >> config.txt

# 4. New hash of the modified file
$ sha256sum config.txt
bbd7b221e620b35e51bda162276e595fb24263fb3312b327cae37403ac840016  config.txt

# 5. Verify modified file against the baseline
$ sha256sum -c config.sha256
config.txt: FAILED
sha256sum: WARNING: 1 computed checksum did NOT match
```
## Observation
While the file was unchanged, `sha256sum -c` reported `config.txt: OK`. After appending a single line, the digest changed completely, from `7e8320...88dfc` to `bbd7b2...40016`, with no resemblance to the original, and the same check reported `config.txt: FAILED`. A one-line edit flipped essentially the entire hash, and the mismatch was detected immediately.

## Concept
This is **file integrity** verified with a **cryptographic hash (SHA-256)**. A hash maps any input to a fixed 256-bit digest; changing even one byte produces a totally different, unpredictable digest (the **avalanche effect**), and it is computationally infeasible to find two inputs with the same hash. So a recomputed hash that matches the baseline means the bytes are unchanged, and any mismatch means the file was altered.

## Defense (how hashing is used, and its limits)
- **Integrity baseline:** record the hash of a known-good file, then re-verify later with `sha256sum -c`. A mismatch flags tampering or corruption.
- **Protect the baseline:** the stored hash must live somewhere the attacker cannot also change (read-only media, a signed manifest, a separate trusted host). If an attacker can edit both the file and its `.sha256`, they can simply recompute the hash and the check passes, so a plain hash alone only detects *accidental* or *unprivileged* tampering.
- **For authenticity, add a key:** a digital signature (GPG, a private key) or a MAC (a shared secret) binds the digest to an identity, so it cannot be recomputed by just anyone. Optionally `chattr +i` can make the baseline file immutable to resist tampering.

## Verification
Same file, same baseline, two states:
- Unchanged: `sha256sum -c` -> `config.txt: OK`.
- After a one-line modification: `sha256sum -c` -> `config.txt: FAILED` (exit code 1).
The switch from OK to FAILED on the identical command is direct proof the hash detected the change.

## Reflection
If we trusted the file without an independently protected baseline, the integrity check would give false confidence: an attacker who can modify `config.txt` can usually also recompute and overwrite `config.sha256`, making the tampered file verify as OK. Integrity checking only works when the baseline hash is stored out of the attacker's reach. And even a perfect integrity check does not prove authenticity, it says the bytes are unchanged, not who produced them, which is why signatures or MACs are needed when origin matters.

## Answers to "Think about it"

**38. What changed in the hash?**
Essentially all of it. Appending one line changed the file's bytes, and SHA-256 produced a completely different 256-bit digest (`7e8320...88dfc` became `bbd7b2...40016`) with no visible relationship to the original. This avalanche effect is why even a tiny change is obvious.

**39. Does a hash prove who created the file?**
No. A hash only shows whether the contents match a known digest, which is integrity, not origin. Anyone can compute the SHA-256 of any file and anyone can record a new baseline after changing it, so the hash says nothing about who wrote or approved the file.

**40. Why is authenticity a different property from integrity?**
Integrity means the data has not changed since the baseline; authenticity means it genuinely comes from the claimed source. A plain hash gives only integrity, and an attacker who alters the file can also recompute the hash. Authenticity requires something tied to an identity and a secret, a digital signature (private key) or a MAC (shared key), that an attacker cannot forge without the key.

## Evidence files
- `config.txt` — the configuration file (now holding the appended "Unexpected change" line).
- `config.sha256` — the baseline SHA-256 recorded before tampering.
- `01-integrity.txt` — full transcript: baseline `OK`, then `FAILED` after the file was modified.
