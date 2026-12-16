/* AS SEM FILTRO — proteção de páginas privadas.
   A sessão Supabase sozinha não basta: o usuário também precisa existir em public.members. */
(() => {
 const SUPABASE_URL="https://eohogdklouegwskjzegs.supabase.co";
 const SUPABASE_KEY="sb_publishable_621R0rpjydwZ0WRSSXi4Q_NeAgAICd";
 const client=window.supabase.createClient(SUPABASE_URL,SUPABASE_KEY);
 const page=document.body;
 page.style.visibility="hidden";
 const deny=async()=>{
  await client.auth.signOut();
  window.location.replace(new URL("login.html",window.location.href).href);
 };
 client.auth.getSession().then(async({data,error})=>{
  if(error||!data.session){window.location.replace(new URL("login.html",window.location.href).href);return;}
  const {data:profile,error:profileError}=await client.from("members").select("id,display_name,role").eq("id",data.session.user.id).maybeSingle();
  if(profileError||!profile||!["admin","member"].includes(profile.role)){await deny();return;}
  page.style.visibility="visible";
  const top=document.querySelector(".top .wrap");
  if(top){
   const area=document.createElement("div");area.style.cssText="display:flex;align-items:center;gap:10px;flex-wrap:wrap";
   const who=document.createElement("span");who.style.cssText="font-weight:800;font-size:.82rem";who.textContent=profile.role==="admin"?"Administradora":"Participante";
   const out=document.createElement("button");out.type="button";out.textContent="Sair";out.style.cssText="font:800 .85rem system-ui;padding:8px 12px;border:2px solid #191919;background:#f6f1e7;cursor:pointer";
   out.addEventListener("click",async()=>{await client.auth.signOut();window.location.replace("login.html");});
   area.append(who,out);top.append(area);
  }
 }).catch(()=>{window.location.replace(new URL("login.html",window.location.href).href);});
})();
