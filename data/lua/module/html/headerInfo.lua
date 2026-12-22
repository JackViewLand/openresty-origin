local tool = require 'module/toolModule'
local cjson = require "cjson"
local _M ={}

local function getGeneral()
    local general = {}
    general['http_status'] = ngx.ctx.status
    general['http_protocol'] = ngx.req.http_version()
    general['tls_version'] = ngx.var.ssl_protocol
    general['request_url'] = ngx.ctx.request_uri
    general['method'] = ngx.ctx.method
    general['request_port'] = ngx.ctx.port
    general['client_ip'] = ngx.ctx.remote_addr
    return general
end

local function getRequestHeaders()
    return ngx.req.get_headers() or {}
end

-- 用途: 回傳請求 args 的 table, rewrite 階段已解析時沿用 ngx.ctx.args
local function getRequestArgs()
    local requestArgs = ngx.ctx.args
    if type(requestArgs) == "table" then
        return requestArgs
    end
    return ngx.req.get_uri_args() or {}
end

local function getResponseHeaders()
    return ngx.resp.get_headers() or {}
end

-- 用途: 逐項印出 key: value, 值是 table (同名多個) 時轉成 json, 其他型別 (boolean 等) 轉成字串
local function sayItems(items)
    for itemKey, itemValue in pairs(items) do
        local valueText = ""
        if type(itemValue) == "table" then
            valueText = cjson.encode(itemValue)
        else
            valueText = tostring(itemValue)
        end
        ngx.say(tostring(itemKey)..": "..valueText)
    end
end

local function show()
    local prepareInfo = ngx.shared.prepareInfo
    local container = prepareInfo:get("SERVER")
    -- server_name 每個請求重新取, 放在模組層級會一直沿用第一個請求的值
    local serverName = ngx.var.server_name or ""
    ngx.header.content_type = 'text/plain'
    ngx.say("Information ViewController")
    ngx.say("==== "..serverName.." =====")
    ngx.say(container)
    ngx.say(" ")

    ngx.say("---------General----------")
    sayItems(getGeneral())
    ngx.say(" ")
    ngx.say("-----Request Headers------")
    sayItems(getRequestHeaders())
    ngx.say(" ")
    ngx.say("-------Request args-------")
    sayItems(getRequestArgs())
    ngx.say(" ")
    ngx.say("-----Response Headers-----")
    sayItems(getResponseHeaders())
    ngx.say(" ")
end

_M.show = show

return _M
