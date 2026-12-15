-- =====================================================================
-- Gelato Control: ассортимент мороженого — 11 вкусов
-- НЕ ВЫПОЛНЕНО НИГДЕ. Подготовлено 15.12.2026. Выполнять только по решению владельца.
-- Запускать в Supabase → SQL Editor. Ничего не удаляет: позиции уходят в АРХИВ
-- (data.active = false — тот же статус «В архиве», что в программе в карточке позиции).
-- История продаж, остатки и отчёты не меняются.
-- Работает только с позициями каталога (coll='items') вида «Готовая продукция» (finished).
-- Совпадение по названию — по части слова, без учёта регистра.
-- ВАЖНО: сначала выполните ШАГ 0 и проверьте список, потом остальное.
-- =====================================================================

-- ШАГ 0. ПРОСМОТР (ничего не меняет). Какие позиции будут затронуты.
-- Если в списке что-то лишнее или чего-то не хватает — не продолжать, сообщить разработчику.
select id, data->>'name' as название, data->>'sub' as подкатегория, data->>'active' as активна,
  case
    when data->>'name' ilike '%молочн%' or data->>'name' ilike '%пломбир%' or data->>'name' ilike '%брюле%'
      or data->>'name' ilike '%капучино%' or data->>'name' ilike '%рафаэлло%' or data->>'name' ilike '%рафаело%'
      or data->>'name' ilike '%лесной орех%' or data->>'name' ilike '%тирамису%' or data->>'name' ilike '%айриш%'
      or (data->>'sub' = 'Сорбеты' and data->>'name' not ilike '%манго%' and data->>'name' not ilike '%малин%' and data->>'name' not ilike '%вишн%')
      then 'В АРХИВ'
    when data->>'name' ilike '%карамел%' and data->>'name' not ilike '%брюле%' and data->>'name' not ilike '%солён%' and data->>'name' not ilike '%солен%'
      then 'ПЕРЕИМЕНОВАТЬ → солёная карамель'
    when data->>'name' ilike '%голубое небо%' then 'ПЕРЕИМЕНОВАТЬ → бабл гам'
    else 'оставить'
  end as действие
from public.docs
where coll = 'items' and data->>'kind' = 'finished' and coalesce(data->>'line','ice') = 'ice'
order by 5, 2;

-- ШАГ 1–3 выполнять одним запуском (в одной транзакции).
begin;

-- ШАГ 1. Резервная копия затрагиваемых позиций (для отката). Если таблица уже есть — стоп, не затирать.
create table public.docs_backup_assortment_11 as
  select * from public.docs where coll = 'items' and data->>'kind' = 'finished';

-- ШАГ 2. Архивирование (не удаление).
update public.docs
set data = jsonb_set(data, '{active}', 'false'::jsonb), updated_at = now()
where coll = 'items' and data->>'kind' = 'finished' and coalesce(data->>'line','ice') = 'ice'
  and coalesce(data->>'active','true') <> 'false'
  and (
       data->>'name' ilike '%молочн%' or data->>'name' ilike '%пломбир%' or data->>'name' ilike '%брюле%'
    or data->>'name' ilike '%капучино%' or data->>'name' ilike '%рафаэлло%' or data->>'name' ilike '%рафаело%'
    or data->>'name' ilike '%лесной орех%' or data->>'name' ilike '%тирамису%' or data->>'name' ilike '%айриш%'
    -- все сорбеты, кроме манго, малины, вишни:
    or (data->>'sub' = 'Сорбеты' and data->>'name' not ilike '%манго%' and data->>'name' not ilike '%малин%' and data->>'name' not ilike '%вишн%')
  );

-- ШАГ 3. Переименования.
update public.docs
set data = jsonb_set(data, '{name}', to_jsonb('Солёная карамель'::text)), updated_at = now()
where coll = 'items' and data->>'kind' = 'finished'
  and data->>'name' ilike '%карамел%' and data->>'name' not ilike '%брюле%'
  and data->>'name' not ilike '%солён%' and data->>'name' not ilike '%солен%'
  and lower(trim(data->>'name')) = 'карамель';   -- только точное «Карамель»; иное — вручную, см. просмотр

update public.docs
set data = jsonb_set(data, '{name}', to_jsonb('Бабл гам'::text)), updated_at = now()
where coll = 'items' and data->>'kind' = 'finished'
  and lower(trim(data->>'name')) = 'голубое небо';

-- ШАГ 4. 11-й ВКУС — ЗАГЛУШКА. Название владелец ещё не прислал, ничего не придумываем.
-- Когда название будет известно: либо переименовать/вернуть из архива существующую позицию, либо создать новую
-- в программе (Справочники → Позиции) — так сразу заполнятся цена, штрихкод, рецептура.
-- Пример возврата из архива (раскомментировать и подставить id и название):
-- update public.docs set data = jsonb_set(jsonb_set(data,'{active}','true'::jsonb),'{name}',to_jsonb('<НАЗВАНИЕ 11-го ВКУСА>'::text)), updated_at=now()
--   where coll='items' and id='<ID позиции>';

commit;

-- ШАГ 5. Проверка: должно остаться 11 активных вкусов (с учётом 11-го).
select data->>'name' as название from public.docs
where coll='items' and data->>'kind'='finished' and coalesce(data->>'line','ice')='ice'
  and coalesce(data->>'active','true') <> 'false' order by 1;

-- ОТКАТ (если что-то не так): вернуть позиции из резервной копии.
-- update public.docs d set data = b.data, updated_at = now()
--   from public.docs_backup_assortment_11 b where d.coll = b.coll and d.id = b.id;
