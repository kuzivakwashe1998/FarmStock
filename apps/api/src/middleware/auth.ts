import type { NextFunction, Request, Response } from 'express';
import { createClient, type SupabaseClient, type User } from '@supabase/supabase-js';
import { config } from '../config.js';

declare global { namespace Express { interface Request { user?: User; db?: SupabaseClient } } }
export async function authenticate(req:Request,res:Response,next:NextFunction){
 const header=req.headers.authorization;
 if(!header?.startsWith('Bearer ')){res.status(401).json({error:'authentication_required'});return;}
 const token=header.slice(7);
 const db=createClient(config.SUPABASE_URL,config.SUPABASE_ANON_KEY,{auth:{persistSession:false,autoRefreshToken:false},global:{headers:{Authorization:`Bearer ${token}`}}});
 const {data,error}=await db.auth.getUser(token);
 if(error||!data.user){res.status(401).json({error:'invalid_or_expired_session'});return;}
 req.db=db;req.user=data.user;next();
}
export function requireDb(req:Request,res:Response):SupabaseClient|null{if(!req.db){res.status(401).json({error:'authentication_required'});return null;}return req.db;}
export async function assertPermission(db:SupabaseClient,userId:string,orgId:string,permission:string){
 const {data:member,error}=await db.from('organisation_members').select('role_id').eq('organisation_id',orgId).eq('user_id',userId).eq('status','active').maybeSingle();
 if(error||!member)return false;
 const {data}=await db.from('role_permissions').select('permission_code').eq('role_id',member.role_id).eq('permission_code',permission).maybeSingle();
 return !!data;
}
