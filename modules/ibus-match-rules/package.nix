{ ibus }:

ibus.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    ./normalize-remove-match-sender.patch
    ./destroy-empty-match-rules.patch
  ];

  # This headless test includes the upstream two-client disconnect regression.
  # Do not enable the full IBus suite, which requires a graphical test session.
  postBuild = (old.postBuild or "") + ''
    make -C bus test-matchrule
    ./bus/test-matchrule
  '';
})
