using System;
using System.Runtime.InteropServices;
public sealed class Metrics5600: IDisposable {
 [DllImport("amdadlx64.dll",CallingConvention=CallingConvention.Cdecl)] static extern int ADLXQueryFullVersion(out ulong version);
 [DllImport("amdadlx64.dll",CallingConvention=CallingConvention.Cdecl)] static extern int ADLXInitialize(ulong version,out IntPtr system);
 [DllImport("amdadlx64.dll",CallingConvention=CallingConvention.Cdecl)] static extern int ADLXTerminate();
 delegate int Get(IntPtr a,out IntPtr b);
 delegate int At(IntPtr a,uint i,out IntPtr b);
 delegate int Current(IntPtr a,IntPtr gpu,out IntPtr b);
 delegate int Number(IntPtr a,out int b);
 delegate int Real(IntPtr a,out double b);
 delegate long Release(IntPtr a);
 static Delegate Fn(IntPtr obj,int index,Type type) {
   return Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(obj),index*IntPtr.Size),type);
 }
 static void Check(int code) { if(code!=0)throw new Exception("ADLX status "+code); }
 static void Drop(IntPtr obj){if(obj!=IntPtr.Zero)((Release)Fn(obj,1,typeof(Release)))(obj);}
 IntPtr list,gpu,monitor;
 bool active;
 public Metrics5600(){
   ulong version; IntPtr system;
   Check(ADLXQueryFullVersion(out version));
   Check(ADLXInitialize(version,out system));active=true;
   try{
     Check(((Get)Fn(system,1,typeof(Get)))(system,out list));
     Check(((Get)Fn(system,9,typeof(Get)))(system,out monitor));
     for(uint i=0;i<16;i++){
       IntPtr name;
       Check(((At)Fn(list,11,typeof(At)))(list,i,out gpu));
       Check(((Get)Fn(gpu,7,typeof(Get)))(gpu,out name));
       if(Marshal.PtrToStringAnsi(name).Contains("5600M"))return;
       Drop(gpu);gpu=IntPtr.Zero;
     }
     throw new Exception("5600M not present");
   }catch{Dispose();throw;}
 }
 public object[] Sample(){
    IntPtr m;
    Check(((Current)Fn(monitor,18,typeof(Current)))(monitor,gpu,out m));
    try {
      object[] result=new object[13];
      foreach(int i in new[]{4,7,8,9,10}){
        double v;
        if(((Real)Fn(m,i,typeof(Real)))(m,out v)==0)result[i]=v;
      }
      foreach(int i in new[]{5,6,12}){
        int v;
        if(((Number)Fn(m,i,typeof(Number)))(m,out v)==0)result[i]=v;
      }
      return result;
    } finally {Drop(m);}
 }
 public void Dispose(){if(active){active=false;Drop(monitor);Drop(gpu);Drop(list);ADLXTerminate();}}
}
