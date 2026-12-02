# Merge dnsmasq-derived records into a mihomo YAML configuration.
# Inputs: config.yaml, hosts.tsv (domain<TAB>ip), policy.tsv (domain<TAB>server).
# The dnsmasq values win over subscription values with the same key.

function trim(s) {
	sub(/^[ \t\r]+/, "", s)
	sub(/[ \t\r]+$/, "", s)
	return s
}

function yaml_key(s,   k) {
	k = trim(s)
	sub(/:.*/, "", k)
	if (k ~ /^'.*'$/) {
		sub(/^'/, "", k)
		sub(/'$/, "", k)
	} else if (k ~ /^".*"$/) {
		sub(/^"/, "", k)
		sub(/"$/, "", k)
	}
	return k
}

function quote(s) {
	gsub(/'/, "''", s)
	return "'" s "'"
}

function load_tsv(file, dest, multi,   line, p, k, v) {
	while ((getline line < file) > 0) {
		sub(/^\357\273\277/, "", line)
		sub(/\r$/, "", line)
		p = index(line, "\t")
		if (p <= 1) continue
		k = substr(line, 1, p - 1)
		v = substr(line, p + 1)
		if (k != "" && v != "") {
			if (multi && (k in dest)) dest[k] = dest[k] ", " v
			else dest[k] = v
		}
	}
	close(file)
}

function flush_hosts(   i, key, body, first) {
	if (!host_seen) return
	if (host_count == 0 && new_host_count == 0) {
		host_seen = 0
		host_count = 0
		return
	}
	print "hosts:"
	for (i = 1; i <= host_count; i++) {
		body = host_body[i]
		if (body ~ /^[ \t]*($|#)/) {
			print body
			continue
		}
		key = yaml_key(body)
		if (key in new_hosts) continue
		print body
	}
	if (new_host_count > 0) {
		print "  # --- dnsmasq-sync hosts begin ---"
		for (key in new_hosts) print "  " quote(key) ": " new_hosts[key]
		print "  # --- dnsmasq-sync hosts end ---"
	}
	host_seen = 0
	host_count = 0
}

function policy_key(line) {
	return yaml_key(line)
}

function parse_policy(   i, j, key, body, child, n) {
	for (key in old_policy) delete old_policy[key]
	for (key in old_policy_order) delete old_policy_order[key]
	policy_count = 0
	for (i = 1; i <= dns_count; i++) {
		body = dns_body[i]
		if (body ~ /^  nameserver-policy:[ \t]*($|#)/) {
			j = i + 1
			while (j <= dns_count) {
				child = dns_body[j]
				if (child !~ /^[ \t]/) break
				if (child ~ /^    [^ \t#]/) {
					key = policy_key(child)
					if (key != "") {
						policy_count++
						old_policy_order[policy_count] = key
						old_policy[key] = child "\n"
					}
				} else if (policy_count > 0) {
					old_policy[old_policy_order[policy_count]] = old_policy[old_policy_order[policy_count]] child "\n"
				}
				j++
			}
			# Mark the old block for removal.
			for (k = i; k < j; k++) dns_body[k] = ""
			i = j - 1
		}
	}
}

function flush_dns(   i, body, key, n) {
	if (!dns_seen) return
	use_hosts_seen = 0
	parse_policy()
	print "dns:"
	for (i = 1; i <= dns_count; i++) {
		body = dns_body[i]
		if (body == "") continue
		if (body ~ /^  use-hosts:/ && new_host_count > 0) {
			use_hosts_seen = 1
			print "  use-hosts: true"
			continue
		}
		print body
	}
	if (new_host_count > 0 && !use_hosts_seen) print "  use-hosts: true"
	if (policy_count > 0 || new_policy_count > 0) {
		print "  nameserver-policy:"
		for (i = 1; i <= policy_count; i++) {
			key = old_policy_order[i]
			if (key in new_policy) continue
			printf "%s", old_policy[key]
		}
		if (new_policy_count > 0) {
			print "    # --- dnsmasq-sync policy begin ---"
			for (key in new_policy) print "    " quote(key) ": [" new_policy[key] "]"
			print "    # --- dnsmasq-sync policy end ---"
		}
	}
	dns_seen = 0
	dns_count = 0
	policy_count = 0
}

# Split a flow-style dns value at top-level commas, preserving arrays/maps.
function flow_parts(s, out,   i, c, q, depth, part, n) {
	n = 0
	part = ""
	depth = 0
	q = 0
	for (i = 1; i <= length(s); i++) {
		c = substr(s, i, 1)
		if (q) {
			part = part c
			if (c == q) q = 0
			continue
		}
		if (c == "'" || c == "\"") {
			q = c
			part = part c
		} else if (c == "[" || c == "{") {
			depth++
			part = part c
		} else if (c == "]" || c == "}") {
			depth--
			part = part c
		} else if (c == "," && depth == 0) {
			out[++n] = trim(part)
			part = ""
		} else {
			part = part c
		}
	}
	if (trim(part) != "") out[++n] = trim(part)
	return n
}

BEGIN {
	load_tsv(hosts_file, new_hosts)
	load_tsv(policy_file, new_policy, 1)
	for (new_host_count in new_hosts) new_host_count++
	for (new_policy_count in new_policy) new_policy_count++
}

{ sub(/\r$/, "", $0) }

/^[ \t]*# --- dnsmasq-sync hosts begin ---$/ { sync_skip = 1; next }
/^[ \t]*# --- dnsmasq-sync hosts end ---$/ { sync_skip = 0; next }
/^[ \t]*# --- dnsmasq-sync policy begin ---$/ { sync_skip = 1; next }
/^[ \t]*# --- dnsmasq-sync policy end ---$/ { sync_skip = 0; next }
sync_skip { next }

/^hosts:[ \t]*($|#)/ {
	host_ever_seen = 1
	flush_dns()
	flush_hosts()
	host_seen = 1
	next
}

/^dns:[ \t]*\{/ {
	flush_hosts()
	flush_dns()
	dns_ever_seen = 1
	line = $0
	sub(/^dns:[ \t]*\{/, "", line)
	sub(/\}[ \t]*$/, "", line)
	n = flow_parts(line, parts)
	dns_seen = 1
	for (i = 1; i <= n; i++) dns_body[++dns_count] = "  " parts[i]
	next
}

/^dns:[ \t]*($|#)/ {
	flush_hosts()
	flush_dns()
	dns_ever_seen = 1
	dns_seen = 1
	next
}

/^[^ \t#]/ {
	if (host_seen) flush_hosts()
	if (dns_seen) flush_dns()
}

{
	if (host_seen) {
		host_body[++host_count] = $0
		next
	}
	if (dns_seen) {
		if ($0 ~ /^  use-hosts:/) use_hosts_seen = 1
		dns_body[++dns_count] = $0
		next
	}
	print
}

END {
	if (host_seen) flush_hosts()
	if (dns_seen) flush_dns()
	if (!host_ever_seen && new_host_count > 0) {
		print "hosts:"
		print "  # --- dnsmasq-sync hosts begin ---"
		for (key in new_hosts) print "  " quote(key) ": " new_hosts[key]
		print "  # --- dnsmasq-sync hosts end ---"
	}
	if (!dns_ever_seen && new_policy_count > 0) {
		print "dns:"
		print "  enable: true"
		print "  nameserver-policy:"
		print "    # --- dnsmasq-sync policy begin ---"
		for (key in new_policy) {
			if (index(new_policy[key], ", ")) print "    " quote(key) ": [" new_policy[key] "]"
			else print "    " quote(key) ": " new_policy[key]
		}
		print "    # --- dnsmasq-sync policy end ---"
	}
}
