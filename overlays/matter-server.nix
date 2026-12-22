_: prev: {
  python-matter-server = prev.python-matter-server.overrideAttrs (old: {
    # Cryptography 50 rejects an NXP DCL certificate that older versions warned
    # about. Skip malformed roots so one vendor cannot prevent server startup.
    # Without the patch the unit stays active but never opens port 5580.
    # Attestation still uses only successfully parsed roots, including IKEA's.
    patches = (old.patches or [ ]) ++ [ ./matter-server-invalid-paa.patch ];
  });
}
