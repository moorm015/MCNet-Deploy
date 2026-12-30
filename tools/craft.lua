local disk={}
mockDisk=disk
sleep=function() end
fs=nil
writes,bytes,clock,errors=0,0,0,""
os={clock=function() return clock end,day=function() return 1 end,
    time=function() return 12 end,getComputerID=function() return 7 end}
io,package,require,loadfile=nil,nil,nil,nil
print=function(x) if tostring(x):match("^FAIL") then errors=errors..tostring(x).."\n" end end
colors={}
for i,c in ipairs({"white","orange","magenta","lightBlue","yellow","lime","pink","gray","lightGray","cyan","purple","blue","brown","green","red","black"}) do colors[c]=2^(i-1) end
colors.test=function(a,b) return a%(2*b)>=b end
colors.combine=function(a,b) return colors.test(a,b) and a or a+b end
fs={combine=function(a,b) return a.."/"..b end,exists=function(p) return disk[p]~=nil or source[p]~=nil end,
getDir=function(p) return p:match("^(.*)/") or "" end,
makeDir=function(p) disk[p]=true end,isDir=function(p) return disk[p]==true end,
delete=function(p)
    disk[p]=nil
    for k in pairs(disk) do if k:sub(1,#p+1)==p.."/" then disk[k]=nil end end
end,
move=function(p,q) assert(disk[p] and not disk[q],p.." -> "..q);disk[q]=disk[p];disk[p]=nil end,
getSize=function(p) return #(disk[p] or source[p]) end,
getFreeSpace=function() return 1000000 end}
function fs.open(p,mode)
    local s=disk[p] or source[p]
    if mode=="r" then if s then return {readAll=function() return s end,close=function() end} end return end
    local buf=mode=="a" and (s or "") or ""
    return {write=function(t) buf=buf..t end,close=function() disk[p]=buf;writes=writes+1;bytes=bytes+#buf end}
end
function dofile(p) return assert(loadstring(assert(disk[p] or source[p],p),"@"..p))() end
local function encode(v)
    if type(v)=="string" then return string.format("%q",v) end
    if type(v)~="table" then return tostring(v) end
    local t={}
    for k,x in pairs(v) do t[#t+1]="["..encode(k).."]="..encode(x) end
    return "{"..table.concat(t,",").."}"
end
textutils={serialize=encode}
