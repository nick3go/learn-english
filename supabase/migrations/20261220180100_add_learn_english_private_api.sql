create or replace function public.learn_english_get_data(p_username text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_result jsonb;
begin
  if p_username is null or length(btrim(p_username)) = 0 or length(p_username) > 80 then
    raise exception 'Username must be between 1 and 80 characters';
  end if;
  insert into learn_english_private.learners(username) values(p_username) on conflict do nothing;
  select jsonb_build_object(
    'lessons', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l.id, 'title', l.title, 'description', l.description, 'sort_order', l.sort_order,
        'words', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id',w.id,'english',w.english,'slovenian',w.slovenian,
            'example_english',w.example_english,'example_slovenian',w.example_slovenian,'sort_order',w.sort_order
          ) order by w.sort_order,w.english)
          from learn_english_private.words w where w.lesson_id=l.id
        ),'[]'::jsonb)
      ) order by l.sort_order,l.created_at)
      from learn_english_private.lessons l where l.is_published
    ),'[]'::jsonb),
    'progress', coalesce((
      select jsonb_agg(jsonb_build_object(
        'word_id',p.word_id,'correct_count',p.correct_count,
        'incorrect_count',p.incorrect_count,'last_practised_at',p.last_practised_at
      )) from learn_english_private.progress p where p.username=p_username
    ),'[]'::jsonb)
  ) into v_result;
  return v_result;
end;
$$;

create or replace function public.learn_english_admin_data()
returns jsonb language sql security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',l.id,'title',l.title,'description',l.description,'sort_order',l.sort_order,
    'is_published',l.is_published,
    'words',coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',w.id,'english',w.english,'slovenian',w.slovenian,
        'example_english',w.example_english,'example_slovenian',w.example_slovenian,'sort_order',w.sort_order
      ) order by w.sort_order,w.english)
      from learn_english_private.words w where w.lesson_id=l.id
    ),'[]'::jsonb)
  ) order by l.sort_order,l.created_at),'[]'::jsonb)
  from learn_english_private.lessons l;
$$;

create or replace function public.learn_english_record_answer(p_username text,p_word_id uuid,p_is_correct boolean)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if p_username is null or length(btrim(p_username))=0 or length(p_username)>80 then
    raise exception 'Username must be between 1 and 80 characters';
  end if;
  insert into learn_english_private.learners(username) values(p_username) on conflict do nothing;
  insert into learn_english_private.progress(username,word_id,correct_count,incorrect_count,last_practised_at)
  values(p_username,p_word_id,case when p_is_correct then 1 else 0 end,case when p_is_correct then 0 else 1 end,now())
  on conflict(username,word_id) do update set
    correct_count=learn_english_private.progress.correct_count+excluded.correct_count,
    incorrect_count=learn_english_private.progress.incorrect_count+excluded.incorrect_count,
    last_practised_at=now();
end;
$$;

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
  if extensions.crypt(p_setup_token,v_row.setup_token_hash)<>v_row.setup_token_hash then return false; end if;
  update learn_english_private.admin_settings
    set admin_password_hash=extensions.crypt(p_new_password,extensions.gen_salt('bf',12)),setup_token_hash=null
    where singleton=true;
  return true;
end;
$$;

create or replace function public.learn_english_admin_login(p_password text)
returns boolean language sql security definer set search_path = ''
as $$
  select admin_password_hash is not null and extensions.crypt(p_password,admin_password_hash)=admin_password_hash
  from learn_english_private.admin_settings where singleton=true;
$$;

create or replace function public.learn_english_save_lesson(p_lesson jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_id uuid; v_word jsonb; v_word_id uuid; v_words jsonb:='[]'::jsonb;
begin
  if length(btrim(coalesce(p_lesson->>'title','')))=0 then raise exception 'Lesson title is required'; end if;
  if nullif(p_lesson->>'id','') is null then
    insert into learn_english_private.lessons(title,description,sort_order,is_published)
    values(p_lesson->>'title',coalesce(p_lesson->>'description',''),coalesce((p_lesson->>'sort_order')::integer,0),coalesce((p_lesson->>'is_published')::boolean,true))
    returning id into v_id;
  else
    v_id:=(p_lesson->>'id')::uuid;
    update learn_english_private.lessons set title=p_lesson->>'title',
      description=coalesce(p_lesson->>'description',''),
      sort_order=coalesce((p_lesson->>'sort_order')::integer,0),
      is_published=coalesce((p_lesson->>'is_published')::boolean,true),updated_at=now()
      where id=v_id;
    if not found then raise exception 'Lesson not found'; end if;
  end if;
  delete from learn_english_private.words w
    where w.lesson_id=v_id and not exists(
      select 1 from jsonb_array_elements(coalesce(p_lesson->'words','[]'::jsonb)) as submitted(item)
      where submitted.item->>'id'=w.id::text
    );
  for v_word in select value from jsonb_array_elements(coalesce(p_lesson->'words','[]'::jsonb)) loop
    if length(btrim(coalesce(v_word->>'english','')))=0 or length(btrim(coalesce(v_word->>'slovenian','')))=0 then continue; end if;
    if nullif(v_word->>'id','') is null then
      insert into learn_english_private.words(lesson_id,english,slovenian,example_english,example_slovenian,sort_order)
      values(v_id,v_word->>'english',v_word->>'slovenian',coalesce(v_word->>'example_english',''),coalesce(v_word->>'example_slovenian',''),coalesce((v_word->>'sort_order')::integer,0))
      returning id into v_word_id;
    else
      v_word_id:=(v_word->>'id')::uuid;
      update learn_english_private.words set english=v_word->>'english',slovenian=v_word->>'slovenian',
        example_english=coalesce(v_word->>'example_english',''),example_slovenian=coalesce(v_word->>'example_slovenian',''),
        sort_order=coalesce((v_word->>'sort_order')::integer,0) where id=v_word_id and lesson_id=v_id;
      if not found then
        insert into learn_english_private.words(lesson_id,english,slovenian,example_english,example_slovenian,sort_order)
        values(v_id,v_word->>'english',v_word->>'slovenian',coalesce(v_word->>'example_english',''),coalesce(v_word->>'example_slovenian',''),coalesce((v_word->>'sort_order')::integer,0))
        returning id into v_word_id;
      end if;
    end if;
    v_words:=v_words||jsonb_build_array(jsonb_build_object('id',v_word_id,'english',v_word->>'english','slovenian',v_word->>'slovenian'));
  end loop;
  return jsonb_build_object('id',v_id,'words',v_words);
end;
$$;

create or replace function public.learn_english_delete_lesson(p_lesson_id uuid)
returns void language sql security definer set search_path = ''
as $$ delete from learn_english_private.lessons where id=p_lesson_id; $$;

revoke all on function public.learn_english_get_data(text) from public,anon,authenticated;
revoke all on function public.learn_english_admin_data() from public,anon,authenticated;
revoke all on function public.learn_english_record_answer(text,uuid,boolean) from public,anon,authenticated;
revoke all on function public.learn_english_admin_setup(text,text) from public,anon,authenticated;
revoke all on function public.learn_english_admin_login(text) from public,anon,authenticated;
revoke all on function public.learn_english_save_lesson(jsonb) from public,anon,authenticated;
revoke all on function public.learn_english_delete_lesson(uuid) from public,anon,authenticated;
grant execute on function public.learn_english_get_data(text) to service_role;
grant execute on function public.learn_english_admin_data() to service_role;
grant execute on function public.learn_english_record_answer(text,uuid,boolean) to service_role;
grant execute on function public.learn_english_admin_setup(text,text) to service_role;
grant execute on function public.learn_english_admin_login(text) to service_role;
grant execute on function public.learn_english_save_lesson(jsonb) to service_role;
grant execute on function public.learn_english_delete_lesson(uuid) to service_role;