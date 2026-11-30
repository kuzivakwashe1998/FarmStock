import { create } from 'zustand';
type WorkspaceState={activeOrganisationId:string;setActiveOrganisation:(id:string)=>void};
export const useWorkspaceStore=create<WorkspaceState>(set=>({activeOrganisationId:'',setActiveOrganisation:id=>set({activeOrganisationId:id})}));
