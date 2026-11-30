import { supabase } from './supabase';
export async function api<T>(path:string,init:RequestInit={}):Promise<T>{
 const {data}=await supabase!.auth.getSession();const token=data.session?.access_token;if(!token)throw new Error('Please sign in again.');
 const response=await fetch(`${import.meta.env.VITE_API_URL||'/api'}${path}`,{...init,headers:{'Content-Type':'application/json',Authorization:`Bearer ${token}`,...init.headers}});
 const body=await response.json().catch(()=>({}));if(!response.ok)throw new Error(body.error||`Request failed (${response.status})`);return body as T;
}
export const withOrg=(path:string,id:string)=>`${path}${path.includes('?')?'&':'?'}organisationId=${encodeURIComponent(id)}`;
