module("luci.controller.magpie", package.seeall)

-- Magpie AI 网关控制台：状态 / 启停 / 端口与访问密钥
-- 服务本体由 /etc/init.d/magpie 托管，配置在 /etc/config/magpie

function index()
	entry({"admin", "services", "magpie"}, template("magpie/overview"), _("Magpie AI 网关"), 42).leaf = true
	entry({"admin", "services", "magpie", "api", "status"}, call("api_status"), nil).leaf = true
	entry({"admin", "services", "magpie", "api", "control"}, call("api_control"), nil).leaf = true
	entry({"admin", "services", "magpie", "api", "save"}, call("api_save"), nil).leaf = true
	entry({"admin", "services", "magpie", "api", "regen"}, call("api_regen"), nil).leaf = true
	entry({"admin", "services", "magpie", "api", "setkey"}, call("api_setkey"), nil).leaf = true
end

local function uci_get(key, default)
	local uci = require "luci.model.uci".cursor()
	local v = uci:get("magpie", "main", key)
	if v == nil or v == "" then
		return default
	end
	return v
end

local function read_rss(pid)
	if not pid or pid == "" then
		return 0
	end
	local fh = io.open("/proc/" .. pid .. "/status", "r")
	if not fh then
		return 0
	end
	local rss = 0
	for line in fh:lines() do
		local kb = line:match("^VmRSS:%s+(%d+)")
		if kb then
			rss = tonumber(kb) or 0
			break
		end
	end
	fh:close()
	return rss
end

local function current_pid()
	local out = luci.sys.exec("pidof magpie 2>/dev/null")
	if not out then
		return ""
	end
	return (out:gsub("%s+$", ""):match("^%d+")) or ""
end

function api_status()
	luci.http.prepare_content("application/json")
	local pid = current_pid()
	local port = uci_get("port", "3430")
	local key = uci_get("web_key", "")
	local enabled = uci_get("enabled", "0")
	local lan = uci_get("listen_lan", "0")
	local gwonly = uci_get("gateway_only", "1")
	local ipaddr = uci_get("ipaddr", "")
	if ipaddr == "" then
		local uci = require "luci.model.uci".cursor()
		ipaddr = uci:get("network", "lan", "ipaddr") or "192.168.1.1"
	end
	local suffix = (key ~= "") and ("/?k=" .. key) or ""
	luci.http.write_json({
		code = 2000,
		running = (pid ~= ""),
		pid = pid,
		enabled = enabled,
		port = port,
		key = key,
		lan = lan,
		gateway_only = gwonly,
		rss_kb = read_rss(pid),
		url_local = "http://127.0.0.1:" .. port .. suffix,
		url_lan = "http://" .. ipaddr .. ":" .. port .. suffix,
	})
end

function api_control()
	luci.http.prepare_content("application/json")
	local action = luci.http.formvalue("action") or ""
	if action ~= "start" and action ~= "stop" and action ~= "restart" then
		luci.http.write_json({code = 4001, msg = "bad action"})
		return
	end
	luci.sys.call("/etc/init.d/magpie " .. action .. " >/dev/null 2>&1")
	luci.http.write_json({code = 2000, action = action})
end

function api_save()
	luci.http.prepare_content("application/json")
	local uci = require "luci.model.uci".cursor()
	local port = luci.http.formvalue("port")
	local lan = luci.http.formvalue("lan")
	local gwonly = luci.http.formvalue("gateway_only")

	if port and port ~= "" then
		local p = tonumber(port)
		if not p or p < 1024 or p > 65535 then
			luci.http.write_json({code = 4001, msg = "端口需在 1024-65535"})
			return
		end
		uci:set("magpie", "main", "port", tostring(p))
	end
	if lan ~= nil then
		uci:set("magpie", "main", "listen_lan", (lan == "1") and "1" or "0")
	end
	if gwonly ~= nil then
		uci:set("magpie", "main", "gateway_only", (gwonly == "1") and "1" or "0")
	end
	uci:commit("magpie")
	luci.http.write_json({code = 2000})
end

function api_regen()
	luci.http.prepare_content("application/json")
	local fh = io.open("/dev/urandom", "rb")
	if not fh then
		luci.http.write_json({code = 5001, msg = "urandom unavailable"})
		return
	end
	local raw = fh:read(64) or ""
	fh:close()
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	local out = {}
	for i = 1, 16 do
		local b = string.byte(raw, i) or 0
		out[#out + 1] = chars:sub((b % #chars) + 1, (b % #chars) + 1)
	end
	local key = table.concat(out)
	local uci = require "luci.model.uci".cursor()
	uci:set("magpie", "main", "web_key", key)
	uci:commit("magpie")
	luci.http.write_json({code = 2000, key = key})
end

-- 手动设置管理页访问密钥：magpie 要求 16 位以上，字符集 A-Za-z0-9 - . _ ~
function api_setkey()
	luci.http.prepare_content("application/json")
	local key = luci.http.formvalue("key") or ""

	if #key < 16 then
		luci.http.write_json({code = 4001, msg = "密钥至少 16 位"})
		return
	end
	if not key:match("^[A-Za-z0-9%-%._~]+$") then
		luci.http.write_json({code = 4001, msg = "只允许字母、数字和 - . _ ~"})
		return
	end

	local uci = require "luci.model.uci".cursor()
	uci:set("magpie", "main", "web_key", key)
	uci:commit("magpie")
	luci.http.write_json({code = 2000, key = key})
end
