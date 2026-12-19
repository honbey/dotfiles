return function(config, wezterm)
	config.ssh_domains = config.ssh_domains or {}

	local server = {
		name = "server",
		remote_address = "example.com",
		username = "user",
		--no_agent_auth = true,
		--ssh_backend = "Ssh2",
	}

	if wezterm.target_triple == "x86_64-pc-windows-msvc" then
		server.ssh_option = {
			identityfile = wezterm.home_dir .. "/.ssh/id_ed25519",
		}
	else
		server.ssh_option = {
			identityagent = wezterm.home_dir .. "/.gnupg/S.gpg-agent.ssh",
		}
	end

	table.insert(config.ssh_domains, server)
end
