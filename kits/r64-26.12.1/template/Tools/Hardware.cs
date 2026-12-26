using System;
using System.Runtime.InteropServices;
public static class Hardware5600 {
    [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)] static extern int CM_Locate_DevNodeW(out uint dev,string id,uint flags);
    [DllImport("cfgmgr32.dll")] static extern int CM_Get_First_Log_Conf(out IntPtr conf,uint dev,uint flags);
    [DllImport("cfgmgr32.dll")] static extern int CM_Get_Next_Res_Des(out IntPtr desc,IntPtr prev,uint type,out uint kind,uint flags);
    [DllImport("cfgmgr32.dll")] static extern int CM_Get_Res_Des_Data_Size(out uint size,IntPtr desc,uint flags);
    [DllImport("cfgmgr32.dll")] static extern int CM_Get_Res_Des_Data(IntPtr desc,[Out]byte[] data,uint size,uint flags);
    [DllImport("cfgmgr32.dll")] static extern int CM_Free_Res_Des_Handle(IntPtr desc);
    [DllImport("cfgmgr32.dll")] static extern int CM_Free_Log_Conf_Handle(IntPtr conf);
    static void Ok(int result) {if(result!=0)throw new Exception("CfgMgr32 error "+result);}
    public static long Largest(string id) {
        uint dev,kind,size;
        IntPtr conf,next;
        Ok(CM_Locate_DevNodeW(out dev,id,0));
        Ok(CM_Get_First_Log_Conf(out conf,dev,2));
        IntPtr prev=conf;
        long largest=0;
        try {
            while(true) {
                int rc=CM_Get_Next_Res_Des(out next,prev,0,out kind,0);
                if(rc==15) break;
                Ok(rc);
                if(prev!=conf)CM_Free_Res_Des_Handle(prev);
                prev=next;
                if(kind!=1 && kind!=7)continue;
                Ok(CM_Get_Res_Des_Data_Size(out size,prev,0));
                if(size<24 || size>1048576) throw new Exception("Unexpected memory descriptor");
                byte[] bytes=new byte[size];
                Ok(CM_Get_Res_Des_Data(prev,bytes,size,0));
                long lo=BitConverter.ToInt64(bytes,8),hi=BitConverter.ToInt64(bytes,16);
                if(hi>=lo && lo>=0) largest=Math.Max(largest,checked(hi-lo+1));
            }
        } finally { if(prev!=conf)CM_Free_Res_Des_Handle(prev); CM_Free_Log_Conf_Handle(conf); }
        if(largest==0)throw new Exception("No GPU memory resources found");
        return largest;
    }
    [DllImport("dxgi.dll")] static extern int CreateDXGIFactory1(ref Guid iid,out IntPtr fac);
    delegate int EnumDevice(IntPtr obj,uint index,out IntPtr result);
    delegate int Supports(IntPtr obj);
    delegate int Flags(IntPtr obj,out uint result);
    static Delegate Fn(IntPtr obj,int index,Type type) {
        return Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(obj),index*IntPtr.Size),type);
    }
    public static uint[] Display() {
        Guid factory=new Guid("770aae78-f26f-4dba-a829-253c83d1b387"),output=new Guid("068346e8-aaec-4b84-add7-137f513f77a1");
        IntPtr fac=IntPtr.Zero,adapter=IntPtr.Zero,o=IntPtr.Zero,o6=IntPtr.Zero;
        try {
            Marshal.ThrowExceptionForHR(CreateDXGIFactory1(ref factory,out fac));
            Marshal.ThrowExceptionForHR(((EnumDevice)Fn(fac,12,typeof(EnumDevice)))(fac,0,out adapter));
            Marshal.ThrowExceptionForHR(((EnumDevice)Fn(adapter,7,typeof(EnumDevice)))(adapter,0,out o));
            Marshal.ThrowExceptionForHR(Marshal.QueryInterface(o,ref output,out o6));
            uint flags;
            Marshal.ThrowExceptionForHR(((Flags)Fn(o6,28,typeof(Flags)))(o6,out flags));
            return new uint[]{flags,(uint)((Supports)Fn(o6,23,typeof(Supports)))(o6)};
        }finally { foreach(IntPtr ptr in new[]{o6,o,adapter,fac}) if(ptr!=IntPtr.Zero) Marshal.Release(ptr); }
    }
}
