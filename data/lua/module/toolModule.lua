local ntable = require "table.new"
local concat = table.concat
local cjson = require "cjson"
local path = "/var/log/nginx/lua.log"

local function swrite(content)
    local localTime = ngx.localtime()
    local phase = ngx.get_phase()
    local rspMsg = concat({localTime, phase, content}, ",")
    
    -- log 目錄不存在或沒有寫入權限時 io.open 回傳 nil, 改寫到 nginx error.log
    local file, err = io.open(path,'a+')
    if file then
        file:write(rspMsg.."\n")
        file:close()
    else
        ngx.log(ngx.ERR, "swrite open ", path, " failed: ", err, ", content: ", rspMsg)
    end
end

local function read_file(path)
    local file = io.open(path,"r")
    if file == nil then return false end
    local allfile = file:read("a")
    file:close()
    if allfile == "" then return false end
    return allfile
end

local function fileSize(path)
    local file = io.open(path,"r")
    if not file then 
        ngx.log(ngx.ERR,"not found file: "..tostring(path))
	return 0
    end
    local current = file:seek() -- get current position
    local size = file:seek("end") -- git file size
    file:seek("set", current)
    file:close()
    return size
end

local _M = ntable(0,3)
_M.swrite = swrite
_M.read_file = read_file
_M.fileSize = fileSize

return _M
