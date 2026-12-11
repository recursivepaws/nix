{
  inputs,
  den,
  lib,
  ...
}:
{
  flake-file.inputs = {
    claude-plugins-nix.url = "github:mreimbold/claude-plugins-nix";
    mcp-servers-nix = {
      url = "github:natsukium/mcp-servers-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # NOTE: our own skills (recursivepaws/skills) are deliberately not an input.
    # They link live from ~/Software/skills; see home.activation.linkOwnSkills.

    # Token-optimization skill for Claude Code (terse responses, byte-exact code).
    caveman = {
      url = "github:JuliusBrussee/caveman";
      flake = false;
    };
    # Lazy-senior-dev skill (YAGNI, stdlib first). Registry lacks this plugin,
    # so the skill is symlinked from the repo like caveman.
    ponytail = {
      url = "github:DietrichGebert/ponytail";
      flake = false;
    };
    # Python dev skills (project setup, code quality, testing, security audit).
    python-skills = {
      url = "github:wdm0006/python-skills";
      flake = false;
    };
    # NixOS management skill: rebuild/flake/module best practices, anti-patterns.
    nixos-management-skill = {
      url = "github:michalzubkowicz/nixos-management-skill";
      flake = false;
    };
    # Rust best-practices skill from Apollo's skills collection.
    apollo-skills = {
      url = "github:apollographql/skills";
      flake = false;
    };
    humanizer = {
      url = "github:blader/humanizer";
      flake = false;
    };
    # Reverse-engineer web APIs from HAR captures into Python clients.
    # Pinned: skill was removed from the repo's main branch after this commit.
    reverse-api-engineer = {
      url = "github:kalil0321/reverse-api-engineer/0f37681741faf2670310048c92a00d5bfb1de822";
      flake = false;
    };
    # Resume, cover letter, interview and job-search skills.
    resumeskills = {
      url = "github:paramchoudhary/resumeskills";
      flake = false;
    };
    # Unsplash photo search MCP server (plain server.py, deps from nixpkgs).
    unsplash-mcp = {
      url = "github:cevatkerim/unsplash-mcp";
      flake = false;
    };
  };

  den.aspects.claude =
    { user, ... }:
    {
      # TODO: re-enable for vera once secrets/google-oauth-client-vera.age exists.
      includes = [
        den.aspects.computer-use
      ]
      ++ lib.optional (user != null && user.userName == "work") den.aspects.google-workspace
      # Hevy workout-tracker, job-search and Tailscale MCPs: personal, so vera only.
      # NOTE: hasAspect is cyclic inside `includes`, hence the name check.
      ++ lib.optionals (user != null && user.userName == "vera") [
        den.aspects.hevy
        den.aspects.jobs
        den.aspects.tailscale-mcp
      ];

      nixos =
        { pkgs, ... }:
        let
          # Managed settings cannot be overridden by user settings or auto mode.
          # Commits and pushes always prompt, so they only happen when the user asks.
          gitGate = pkgs.writeShellScript "claude-hook-git-gate" ''
            input=$(cat)
            if [ "$(${pkgs.jq}/bin/jq -r .tool_name <<<"$input")" = Bash ]; then
              ${pkgs.jq}/bin/jq -r .tool_input.command <<<"$input" \
                | grep -qE '\bgit\b[^|;&]*\b(commit|push)\b' || exit 0
            fi
            echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"Commits and pushes need explicit user approval"}}'
          '';
          # Logs fan-out cost per subagent (DOCS: ~/Software/skills/ORCHESTRATION.md).
          # msg_head keeps the "[skill-name]" tag that orchestrator prompts put first.
          subagentLog = pkgs.writeShellScript "claude-hook-subagent-log" ''
            ${pkgs.jq}/bin/jq -c '{ts: (now | todate), agent_type, agent_id,
              msg_len: ((.last_assistant_message // "") | length),
              msg_head: ((.last_assistant_message // "")[:40])}' \
              >> "$HOME/.claude/subagent-log.jsonl" 2>/dev/null || true
          '';
        in
        {
          # This module is emitted once per user.
          # `text` would concatenate the copies into invalid JSON, so use `source`.
          environment.etc."claude-code/managed-settings.json".source =
            pkgs.writeText "managed-settings.json"
              (
                builtins.toJSON {
                  permissions.allow = [
                    # Edit rules also cover Write; a Write(...) rule never matches.
                    "Read(//home/*/Software/tickets/**)"
                    "Edit(//home/*/Software/tickets/**)"
                    # Read-only MCP calls made by background subagent fan-outs.
                    # A background agent cannot answer a permission prompt, so these would stall.
                    "mcp__plugin_linear_linear__get_*"
                    "mcp__plugin_linear_linear__list_*"
                    "mcp__plugin_linear_linear__whoami"
                    "mcp__plugin_hm_slack__channels_list"
                    "mcp__plugin_hm_slack__conversations_history"
                    "mcp__plugin_hm_slack__conversations_replies"
                    "mcp__plugin_hm_slack__conversations_unreads"
                    "mcp__plugin_hm_slack__usergroups_me"
                    "mcp__plugin_hm_slack__saved_list"
                    "mcp__plugin_hm_google-workspace__list_calendars"
                    "mcp__plugin_hm_google-workspace__get_events"
                    "mcp__plugin_hm_google-workspace__search_gmail_messages"
                    "mcp__plugin_hm_google-workspace__get_gmail_*"
                    "mcp__plugin_hm_datadog__get_logs"
                    "mcp__plugin_hm_datadog__list_traces"
                    "mcp__plugin_hm_datadog__query_metrics"
                    "mcp__plugin_hm_snowflake__execute_sql"
                    "mcp__plugin_hm_circleci__get_*"
                    "mcp__plugin_hm_context7__*"
                  ];
                  attribution = {
                    commit = "";
                    pr = "";
                  };
                  hooks.PreToolUse = [
                    {
                      matcher = "Bash|mcp__plugin_hm_git__git_commit|mcp__plugin_hm_github__(push_files|create_or_update_file|delete_file)";
                      hooks = [
                        {
                          type = "command";
                          command = "${gitGate}";
                        }
                      ];
                    }
                  ];
                  hooks.SubagentStop = [
                    {
                      hooks = [
                        {
                          type = "command";
                          command = "${subagentLog}";
                          timeout = 10;
                        }
                      ];
                    }
                  ];
                }
              );
        };

      homeManager =
        {
          pkgs,
          lib,
          config,
          ...
        }:
        let
          claudePluginsPkg =
            inputs.claude-plugins-nix.packages.${pkgs.stdenv.hostPlatform.system}.claude-plugins;
          hasHightouch = user.hasAspect den.aspects.hightouch;
          plugins = [
            "@anthropics/claude-code-plugins/pr-review-toolkit"
            "@anthropics/claude-code-plugins/frontend-design"
            # Design skills: impeccable.style, designwithintent.ai, ui-ux-pro-max
            "@pbakaus/impeccable/impeccable"
            "@ghaida/intent/intent"
            "@nextlevelbuilder/ui-ux-pro-max-skill/ui-ux-pro-max"
            "@anthropics/claude-code-plugins/commit-commands"
            "@anthropics/claude-code-plugins/code-review"
            "@anthropics/claude-plugins-official/code-simplifier"
            "@anthropics/claude-plugins-official/skill-creator"
            "@anthropics/claude-plugins-official/lua-lsp"
            "@anthropics/claude-plugins-official/rust-analyzer-lsp"
          ]
          ++ lib.optionals hasHightouch [
            "@anthropics/claude-plugins-official/linear"
            "@anthropics/claude-plugins-official/typescript-lsp"
          ];
          cavemanGoBin =
            name: hash:
            pkgs.fetchurl {
              url = "https://github.com/JuliusBrussee/caveman/releases/download/bin-v1.1.0/${name}_linux_amd64";
              inherit hash;
              executable = true;
            };
          cavemanCliSrc = pkgs.runCommand "caveman-cli-1.2.1" { } ''
            mkdir -p $out
            tar -xzf ${
              pkgs.fetchurl {
                url = "https://registry.npmjs.org/@caveman-ai/cli/-/cli-1.2.1.tgz";
                hash = "sha256-JMcEXRe0hQPUpMsTNcOkrORtYrvUn2R4O3wgRnQ5X/s=";
              }
            } -C $out --strip-components=1
          '';
          unsplashPython = pkgs.python3.withPackages (
            ps: with ps; [
              fastmcp
              httpx
              python-dotenv
            ]
          );
          caveman = pkgs.writeShellScriptBin "caveman" ''
            export CAVEMAN_PROXY_BIN=${cavemanGoBin "caveman-proxy" "sha256-gMcz1bHL/jtNBLYkdYa+mZVbjsWjhmbOQP8bdhFp6OE="}
            export CAVEMAN_ENGINE_BIN=${cavemanGoBin "caveman-engine" "sha256-GXB3LO1yhUi4Wv0KEmmV2mkIP1vY1G1JccSZjQ6ciJI="}
            export CAVEMAN_MCP_BIN=${cavemanGoBin "caveman-mcp" "sha256-YrMafhSduy1RmUWZOpiLUhvNtt97w4p9Bhhz+SBSemU="}
            export CAVEMEM_BIN=${cavemanGoBin "cavemem" "sha256-zq+WeAIvvaX5BDZMKem8Xpl9BblRxj5HgdNednHtM1g="}
            export CAVEMAN_BROWSE_BIN=${cavemanGoBin "caveman-browse" "sha256-pCaHzj/YYnJsyTHWOyZgUJU+I3NoOf6AARILFlMVmBM="}
            export CAVEMAN_SHRINK_BIN=${cavemanGoBin "caveman-shrink" "sha256-OIVk23kByQs4PZdD/Z3pOm/8JPebrZfN9vZUmxj48DY="}
            export CAVEMAN_TELEMETRY="''${CAVEMAN_TELEMETRY:-0}"
            exec ${pkgs.nodejs}/bin/node ${cavemanCliSrc}/dist/index.js "$@"
          '';
          # Run npx from $HOME so project configs can't interfere.
          # npx's shebang is `env node`, so nodejs has to be on PATH too.
          npxFromHome = pkgs.writeShellScript "npx-from-home" ''
            cd "$HOME"
            export PATH="${pkgs.nodejs}/bin:$PATH"
            exec ${pkgs.nodejs}/bin/npx "$@"
          '';
          # Run uvx from $HOME so project configs can't interfere.
          uvxFromHome = pkgs.writeShellScript "uvx-from-home" ''
            cd "$HOME"
            exec ${pkgs.uv}/bin/uvx "$@"
          '';
          # Deps land in ~/.cache/uv on first launch; wheels rely on nix-ld.
          uvEnv = {
            UV_PYTHON = "${pkgs.python313}/bin/python3";
            UV_PYTHON_DOWNLOADS = "never";
            UV_HTTP_TIMEOUT = "300";
            # nixpkgs python ignores nix-ld, so manylinux wheels need their libs here
            # (greenlet: libstdc++, numpy: libz).
            LD_LIBRARY_PATH = lib.makeLibraryPath [
              pkgs.stdenv.cc.cc.lib
              pkgs.zlib
            ];
          };
          pdfPackages = with pkgs; [
            poppler-utils # pdfinfo, pdftotext, pdftoppm, pdfimages
            qpdf # merge/split/decrypt
            (python3.withPackages (
              ps: with ps; [
                pypdf
                pdfplumber
                reportlab
              ]
            ))
          ];
        in
        {
          imports = with inputs; [
            claude-plugins-nix.homeManagerModules.default
            mcp-servers-nix.homeManagerModules.default
          ];

          # Shared with the MCP aspects (hevy, tailscale-mcp, jobs) as module args.
          _module.args = { inherit npxFromHome uvxFromHome uvEnv; };

          programs = {
            # TODO: make conditional on the presence of the playwright mcp
            git.ignores = [
              ".playwright-mcp/"
            ];
            zsh.initContent =
              let
                agenixHook = pkgs.writeShellScript "claude-hook-agenix" ''
                  if [ -f /run/agenix/agent-env ]; then
                    source /run/agenix/agent-env
                    echo "info: sourced agenix agent-env"
                  else
                    echo "warning: /run/agenix/agent-env not found, agent environment variables may be missing" >&2
                  fi
                '';
              in
              lib.mkOrder 900 ''
                _claude_pre_hooks=(${agenixHook})
                # caveman-wrap auto-invocation is currently disabled; `claude` runs directly.
                # The `caveman` CLI is still installed for manual use: `caveman wrap claude`.
                claude() {
                  for _hook in "''${_claude_pre_hooks[@]}"; do
                    source "$_hook"
                  done
                  command claude "$@"
                }
              '';

            claude-tools = {
              # Enable plugin manager
              claude-plugins = {
                enable = true;
                package = claudePluginsPkg;
                inherit plugins;
              };

              # Enable skills installer
              skills-installer = {
                enable = true;
                package = inputs.claude-plugins-nix.packages.${pkgs.stdenv.hostPlatform.system}.skills-installer;
                clients = [
                  "claude-code"
                ];
                globalSkills = [
                  "@anthropics/skills/pdf"
                ];
              };
            };

            mcp.enable = true;
            claude-code = {
              enable = true;
              enableMcpIntegration = true;
              # Routed through the nirukta repo's devshell because the venv's manylinux wheels dlopen libstdc++/libGL at import time.
              # #headless, not the default shell: that one's shellHook writes to stdout and corrupts the JSON-RPC stream.
              lspServers.nirukta = {
                command = "nix";
                args = [
                  "develop"
                  "path:${config.home.homeDirectory}/Software/nirukta#headless"
                  "-c"
                  "uv"
                  "run"
                  "--project"
                  "${config.home.homeDirectory}/Software/nirukta"
                  "nirukta-lsp"
                ];
                extensionToLanguage = {
                  ".sutra" = "nirukta";
                  ".sloka" = "nirukta";
                };
              };
            };
          };

          mcp-servers.programs = {
            fetch.enable = true;
            context7.enable = true;
            memory.enable = true;
            sequential-thinking.enable = true;
            nixos.enable = true;
            playwright.enable = true;
            filesystem = {
              enable = true;
              args = [ "${config.home.homeDirectory}/Software" ];
            };
            git.enable = true;
            github = {
              enable = true;
              env = {
                GITHUB_PERSONAL_ACCESS_TOKEN = "\${GITHUB_PERSONAL_ACCESS_TOKEN}";
              };
            };
          };

          mcp-servers.settings.servers = {
            vercel = {
              url = "https://mcp.vercel.com";
            };
            sanity = {
              url = "https://mcp.sanity.io";
            };
            figma = {
              url = "https://mcp.figma.com/mcp";
            };
            notion = {
              url = "https://mcp.notion.com/mcp";
            };
            launchdarkly = {
              url = "https://mcp.launchdarkly.com/mcp/launchdarkly";
            };
            # Disabled: nixpkgs marks fastmcp 3 broken under mcp >= 2. Re-enable once fixed,
            # or build from the server's own lockfile like google-workspace.nix.
            # unsplash = {
            #   command = "${unsplashPython}/bin/python";
            #   args = [ "${inputs.unsplash-mcp}/server.py" ];
            #   env = {
            #     UNSPLASH_ACCESS_KEY = "\${UNSPLASH_ACCESS_KEY}";
            #   };
            # };
          }
          # Monarch's, PayPal's and Fastmail's official remote MCPs: personal finance and mail, so vera only. OAuth sign-in on first use.
          // lib.optionalAttrs (user.userName == "vera") {
            monarch.url = "https://api.monarch.com/mcp";
            paypal.url = "https://mcp.paypal.com/mcp";
            fastmail.url = "https://api.fastmail.com/mcp";
            supabase.url = "https://mcp.supabase.com/mcp";
            # Served by the AnkiMCP add-on (programs.anki in users/vera.nix); only up while Anki runs.
            anki.url = "http://127.0.0.1:3141/";
          };

          home.packages = [
            caveman
          ]
          ++ pdfPackages
          ++ lib.optionals hasHightouch (
            with pkgs;
            [
              typescript-language-server
              typescript
            ]
          );

          # Third-party skills are pinned flake inputs, linked per-skill below.
          # Our own come from the ~/Software/skills working copy instead, see home.activation.linkOwnSkills.
          home.file = {
            # Global user memory: loaded into every Claude Code session.
            # Caveman and ponytail rules are inlined rather than "invoke the skill at start":
            # CLAUDE.md is re-sent every turn, so the rules survive compaction and reach subagents.
            ".claude/CLAUDE.md".text = ''
              ${builtins.readFile "${inputs.caveman}/src/rules/caveman-activate.md"}
              ${lib.last (
                lib.splitString "---\n" (builtins.readFile "${inputs.ponytail}/skills/ponytail/SKILL.md")
              )}
              Subagents: follow the caveman voice, skip the ponytail closing lines.
              When in /etc/nixos/, always load the nixos-managing skill.
              Never commit, push, or add a Co-Authored-By trailer unless explicitly asked in the current request. Leave changes in the working tree.
            '';
          }
          # Attr name = skill name, as it appears under ~/.claude/skills.
          // lib.mapAttrs' (name: source: lib.nameValuePair ".claude/skills/${name}" { inherit source; }) {
            caveman = "${inputs.caveman}/skills/caveman";
            ultracave = "${inputs.caveman}/skills/ultracave";
            megacave = "${inputs.caveman}/skills/megacave";
            ponytail = "${inputs.ponytail}/skills/ponytail";
            nixos-managing = "${inputs.nixos-management-skill}/nixos-managing";
            rust-best-practices = "${inputs.apollo-skills}/skills/rust-best-practices";
            # SKILL.md is at this repo's root rather than in a subdirectory.
            humanizer = "${inputs.humanizer}";
            reverse-engineering-api = "${inputs.reverse-api-engineer}/plugins/reverse-api-engineer/skills/reverse-engineering-api";
            project-setup = "${inputs.python-skills}/skills/python/project-setup";
            code-quality = "${inputs.python-skills}/skills/python/code-quality";
            testing-strategy = "${inputs.python-skills}/skills/python/testing-strategy";
            security-audit = "${inputs.python-skills}/skills/python/security-audit";
          }
          # Resume/career skills: personal, so vera only. Links every dir under skills/.
          // lib.optionalAttrs (user.userName == "vera" || true) (
            lib.mapAttrs' (
              name: _:
              lib.nameValuePair ".claude/skills/${name}" { source = "${inputs.resumeskills}/skills/${name}"; }
            ) (builtins.readDir "${inputs.resumeskills}/skills")
          )
          # Full python-skills collection (python/, common/, other langs): vera only.
          # python/ and common/ keep their dir name; other langs get a prefix since go/scala both ship "projects".
          // lib.optionalAttrs (user.userName == "vera") (
            lib.concatMapAttrs (
              lang: _:
              lib.mapAttrs' (
                dir: _:
                lib.nameValuePair ".claude/skills/${
                  if lang == "python" || lang == "common" then dir else "${lang}-${dir}"
                }" { source = "${inputs.python-skills}/skills/${lang}/${dir}"; }
              ) (builtins.readDir "${inputs.python-skills}/skills/${lang}")
            ) (builtins.readDir "${inputs.python-skills}/skills")
          );

          # Linking from the working copy means editing a skill takes effect next session, at the cost of no per-machine pin - refresh elsewhere with `git -C ~/Software/skills pull`.
          # The /nix/store guard leaves a pinned third-party skill of the same name alone rather than clobbering it every rebuild.
          home.activation.linkOwnSkills = lib.hm.dag.entryAfter [ "cloneSoftwareRepos" ] ''
            src="${config.home.homeDirectory}/Software/skills"
            dst="${config.home.homeDirectory}/.claude/skills"
            if [ -d "$src" ]; then
              mkdir -p "$dst"
              # Drop links to skills that have left the working copy.
              # Only $src-pointing links qualify, so pinned store links survive.
              for l in "$dst"/*; do
                case "$(readlink "$l" 2>/dev/null)" in
                  "$src"/*) [ -e "$l/SKILL.md" ] || run rm -f "$l" ;;
                esac
              done
              for d in "$src"/*/; do
                [ -f "$d/SKILL.md" ] || continue
                target="$dst/$(basename "$d")"
                case "$(readlink "$target" 2>/dev/null)" in
                  /nix/store/*) continue ;;
                esac
                # ln -sfn follows a real directory and links inside it.
                # -n only guards symlinks-to-directories.
                [ -L "$target" ] || run rm -rf "$target"
                run ln -sfn "$d" "$target"
              done
            else
              warnEcho "linkOwnSkills: $src is missing; own skills not linked"
            fi
          '';

          # Upstream module doesn't add git to PATH during activation, so clone fails.
          # Override the activation script to fix this (pending upstream PR).
          home.activation.installClaudePlugins = lib.mkForce (
            lib.hm.dag.entryAfter [ "writeBoundary" ] ''
              export PATH="${pkgs.git}/bin:$PATH"
              $DRY_RUN_CMD ${claudePluginsPkg}/bin/claude-plugins list > /dev/null 2>&1 || true
              ${lib.concatMapStringsSep "\n" (plugin: ''
                if ! ${claudePluginsPkg}/bin/claude-plugins list 2>/dev/null | grep -q "${plugin}"; then
                  $VERBOSE_ECHO "Installing plugin: ${plugin}"
                  $DRY_RUN_CMD ${claudePluginsPkg}/bin/claude-plugins install "${plugin}" || true
                fi
              '') plugins}
            ''
          );
        };
    };
}
