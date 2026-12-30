do
    -- v0.10.0 runs this download from a temporary file. Keep it below
    -- one disk write buffer and verify the larger program in memory.
    local pin="3b2f28f9d8c1faffe0402cbfd85fc45bc375f0e5"
    local url="https://raw.githubusercontent.com/moorm015/MCNet-Deploy/"..pin.."/installer/recover.lua"
    local response,why=http.get(url)
    assert(response,why or "Cannot download installer")
    local ok,s=pcall(response.readAll)
    response.close()
    assert(ok and type(s)=="string","Installer read failed")
    s=s:gsub("\r\n","\n")
    if #s==22771-1 then s=s.."\n" end
    assert(#s==22771,"Incomplete installer download")
    local a,b=1,0
    for i=1,#s do
        a=(a+s:byte(i))%65521
        b=(b+a)%65521
    end
    assert(b*65536+a==2209872539,"Installer checksum failed")
    local root,command,proposed=...
    local run=assert(loadstring(s,"@installer/recover.lua"))
    return setfenv(run,getfenv())(root,command,proposed,s)
end
-- MCNet loader complete
