create or replace function public.learn_english_admin_api(p_password text,p_action text,p_data jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_result jsonb; v_id uuid;
begin
  if not public.learn_english_admin_login(p_password) then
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

revoke all on function public.learn_english_get_data(text) from public,anon,authenticated;
revoke all on function public.learn_english_record_answer(text,uuid,boolean) from public,anon,authenticated;
revoke all on function public.learn_english_admin_setup(text,text) from public,anon,authenticated;
revoke all on function public.learn_english_admin_api(text,text,jsonb) from public,anon,authenticated;
grant execute on function public.learn_english_get_data(text) to anon,authenticated;
grant execute on function public.learn_english_record_answer(text,uuid,boolean) to anon,authenticated;
grant execute on function public.learn_english_admin_setup(text,text) to anon,authenticated;
grant execute on function public.learn_english_admin_api(text,text,jsonb) to anon,authenticated;