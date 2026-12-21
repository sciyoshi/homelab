{
  xdg.configFile."wofi/config" = {
    force = true;
    text = ''
      width=540
      height=420
      location=center
      prompt=Search applications…
      insensitive=true
      allow_images=true
      image_size=28
      columns=1
      lines=8
      matching=fuzzy
      no_actions=true
    '';
  };

  xdg.configFile."wofi/style.css" = {
    force = true;
    text = ''
      * {
        all: unset;
        font-family: "FiraCode Nerd Font";
        font-size: 14px;
      }

      window {
        padding: 14px;
        border: 1px solid #353442;
        border-radius: 14px;
        background-color: rgba(24, 24, 32, 0.97);
        color: #e6e1e5;
      }

      #outer-box {
        padding: 4px;
      }

      #input image {
        margin-right: 8px;
      }

      #input {
        margin-bottom: 10px;
        padding: 12px 14px;
        border: 1px solid #353442;
        border-radius: 9px;
        background-color: #20202a;
        color: #ffffff;
      }

      #input:focus {
        border-color: #817f8a;
      }

      #scroll {
        margin: 0;
      }

      #entry {
        padding: 9px 11px;
        border-radius: 8px;
        color: #b8b4c0;
      }

      #entry:selected {
        background-color: #353442;
        color: #ffffff;
      }

      #text:selected {
        color: #c4b5fd;
      }

      #img {
        margin-right: 12px;
      }
    '';
  };
}
