create or replace function public.learn_english_admin_setup(p_setup_token text,p_new_password text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare v_row learn_english_private.admin_settings%rowtype;
begin
  if p_new_password is null or length(p_new_password)<10 or length(p_new_password)>200 then
    raise exception 'Admin password must be at least 10 characters';
  end if;
  select * into v_row from learn_english_private.admin_settings where singleton=true for update;
  if v_row.admin_password_hash is not null or v_row.setup_token_hash is null then return false; end if;
  if p_setup_token is null or extensions.crypt(p_setup_token,v_row.setup_token_hash) is distinct from v_row.setup_token_hash then
    return false;
  end if;
  update learn_english_private.admin_settings
    set admin_password_hash=extensions.crypt(p_new_password,extensions.gen_salt('bf',12)),setup_token_hash=null
    where singleton=true;
  return true;
end;
$$;

create or replace function public.learn_english_admin_login(p_password text)
returns boolean language sql security definer set search_path = ''
as $$
  select coalesce(admin_password_hash is not null and extensions.crypt(p_password,admin_password_hash)=admin_password_hash,false)
  from learn_english_private.admin_settings where singleton=true;
$$;

create or replace function public.learn_english_admin_api(p_password text,p_action text,p_data jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_result jsonb; v_id uuid;
begin
  if public.learn_english_admin_login(p_password) is distinct from true then
    return jsonb_build_object('ok',false,'message','Incorrect admin password');
  end if;
  if p_action='list' then
    return jsonb_build_object('ok',true,'lessons',public.learn_english_admin_data());
  elsif p_action='save' then
    v_result:=public.learn_english_save_lesson(coalesce(p_data,'{}'::jsonb));
    return jsonb_build_object('ok',true,'lesson',v_result);
  elsif p_action='delete' then
    if coalesce(p_data->>'lesson_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      return jsonb_build_object('ok',false,'message','Invalid lesson ID');
    end if;
    v_id:=(p_data->>'lesson_id')::uuid;
    delete from learn_english_private.lessons where id=v_id;
    return jsonb_build_object('ok',true);
  else
    return jsonb_build_object('ok',false,'message','Unknown admin action');
  end if;
end;
$$;