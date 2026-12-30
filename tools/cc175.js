// Run only against a new temporary FileMount per scenario. Exercise the
// real 1.75 buffered FSAPI handles, including their behaviour on disk full.
var input = new java.io.File(arguments[0]);
var FileSystem = Java.type("dan200.computercraft.core.filesystem.FileSystem");
var Mount = Java.type("dan200.computercraft.core.filesystem.FileMount");
var V = Java.type("org.luaj.vm2.LuaValue");
var globals = Packages.org.luaj.vm2.lib.jse.JsePlatform.debugGlobals();
var disk, serial=0;
function handle(index, file) {
    var c=Java.type("dan200.computercraft.core.apis.FSAPI$"+index).class.getDeclaredConstructors()[0];
    c.setAccessible(true);
    return c.newInstance(Java.to([file], "java.lang.Object[]"));
}
function invoke(h, index, args) {
    return h.callMethod(null, index, Java.to(args,"java.lang.Object[]"));
}
function bind(name, fn) {
    var A=Java.extend(Java.type("org.luaj.vm2.lib.TwoArgFunction"), {
        call:function(a,b) {
            var v=fn(String(a.tojstring()),String(b.tojstring()));
            if(v===undefined) return V.NIL;
            return V.valueOf(v);
        }
    });
    globals.set(name,new A());
}
bind("newDisk",function(size) {
    var dir=new java.io.File(input.getParentFile(),"disk"+(++serial));
    disk=new FileSystem("hdd",new Mount(dir,Number(size)));
});
bind("remount",function(size) {
    disk.unload();
    java.lang.System.gc();
    java.lang.System.runFinalization();
    var dir=new java.io.File(input.getParentFile(),"disk"+serial);
    disk=new FileSystem("hdd",new Mount(dir,Number(size)));
});
bind("exists", function(p){return disk.exists(p)});
bind("isDir", function(p){return disk.isDir(p)});
bind("makeDir", function(p){disk.makeDir(p)});
bind("removeFile", function(p){disk.delete(p)});
bind("moveFile", function(p,q){disk.move(p,q)});
bind("getSize", function(p){return Number(disk.getSize(p))});
bind("getFreeSpace", function(){return Number(disk.getFreeSpace(""))});
bind("binaryRead",function(p){
    var f=disk.openForBinaryRead(p), s=new java.lang.StringBuilder(), b;
    try {
        while((b=f.read())>=0) s.append(String.fromCharCode(b));
        return String(s.toString());
    } finally { f.close(); }
});
bind("diskRead", function(p){
    var h=handle(1,disk.openForRead(p));
    try { return String(invoke(h,1,[])[0]); } finally { invoke(h,2,[]); }
});
bind("diskWrite", function(p,s){
    var h=handle(2,disk.openForWrite(p,false));
    try { invoke(h,0,[s]); } finally { invoke(h,2,[]); }
});
var stream=new java.io.FileInputStream(input);
try {
    Packages.org.luaj.vm2.LoadState.load(stream,"@fixture",globals).call();
    stream.close();
} catch(e) {
    print(e);
    java.lang.System.exit(1);
}
// Suspended LuaJ coroutines would keep the JVM running.
java.lang.System.exit(0);
