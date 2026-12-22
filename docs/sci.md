# Desktop operations on sci

For radios, cameras and Google Home see [Home Assistant](home-assistant.md).
For switches see [deployment](deployment.md#manual-switches).

## Recover the root filesystem

[The initrd](../hosts/sci/rollback.nix) resets `root` on `sci-btrfs` from
a read-only `blank` snapshot at boot. `/home`, `/nix`, `/persist` and the
separate `/srv/data` drive survive. Include any new stateful services in
`environment.persistence`.

The login password hash lives in `/persist/passwords/sciyoshi`, outside Git and
the Nix store. Update this protected file when changing the password. `passwd`
changes alone will not survive a reset. Root reset refuses to proceed if the
file is missing or empty.

For troubleshooting, select the `no-rollback` boot specialisation. It adds
`impermanence.disable=1` to skip the root reset while keeping the same Btrfs
mounts. A failed reset blocks the normal root mount. Use this entry or recovery
media to investigate.

## Run Glimmer

[Home Manager](../home/linux/local-llm.nix) installs CUDA llama.cpp, `hf` and
`nvtop` and configures Pi in `~/.config/pi/agent/models.json`. Download
weights independently of rebuilds. Keep the original filenames under
`$GGUF_MODELS_DIR/<publisher>/<repo>` on `/srv/data/dev/ai/models`.
If the model is missing, use the [download and benchmark](#download-and-benchmark)
commands first.

Run `glimmer` for an offline chat with Muse Glimmer 1.5 30B on the RTX 4080.
It starts with an 8K context and low reasoning effort. Use `/exit` to release
the GPU, or `nvtop` in another terminal to watch memory use.

To describe a screenshot in one turn, run

```sh
glimmer --image /path/to/screenshot.png -p "Describe this screenshot." --single-turn
```

If the projector is missing, `glimmer` starts in text-only mode.
Download the projector alongside the model to restore vision.

```sh
repo=unsloth/Muse-Glimmer-1.5-30B-GGUF
mountpoint -q /srv/data && hf download "$repo" mmproj-Muse-Glimmer-1.5-30B-Q8_0.gguf \
  --local-dir "${GGUF_MODELS_DIR:?}/$repo" \
  --revision 3fd47b689ebdc2e160b537717cae869a85e1811a
```

For Pi, close the standalone chat first. Start `glimmer serve` in one terminal,
then run `pi --model local/glimmer` in the project directory in another.
To attach an image, run `pi --model local/glimmer -p @/path/to/screenshot.png "Describe this screenshot."`.

The server listens on `127.0.0.1:9931` and uses a 32K context. Stop it
with Ctrl+C to free VRAM. Nothing starts at login.

### Download and benchmark

To benchmark Glimmer, run the following with the chat closed. If the model
is missing, this first downloads the tested revision.

```sh
repo=unsloth/Muse-Glimmer-1.5-30B-GGUF
file=Muse-Glimmer-1.5-30B-UD-Q4_K_XL.gguf
dir="${GGUF_MODELS_DIR:?}/$repo"
if mountpoint -q /srv/data && [ ! -e "$dir/$file" ]; then
  hf download "$repo" "$file" --local-dir "$dir" \
    --revision ed6648bec6218743a833b54606b4ab8a6fce0d87
fi
llama-bench -m "$dir/$file" -ngl 99 -fa on -p 512 -n 128 -d 0,4096 -r 3
```
