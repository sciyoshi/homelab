_: prev: {
  filebot = prev.filebot.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./filebot-license.patch ];

    installPhase = old.installPhase + ''
      substituteInPlace $out/opt/.filebot.sh-wrapped \
        --replace-fail '-jar "$FILEBOT_HOME/jar/filebot.jar"' '-cp "$FILEBOT_HOME/jar/filebot-license.jar:$FILEBOT_HOME/jar/filebot.jar" "net.filebot.Main"'
    '';
  });
}
