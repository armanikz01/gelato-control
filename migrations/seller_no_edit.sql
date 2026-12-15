-- Gelato Control: продавцу запрещено изменять и удалять операции (решение владельца 15.12.2026).
-- Продавец по-прежнему может ДОБАВЛЯТЬ продажи, смены, возвраты, разницу кассы и ЗАКРЫВАТЬ СМЕНУ
-- (закрытие смены — это обновление записи смены, поэтому для type='shift' обновление оставлено).
-- Остальные роли не затрагиваются. Откат: выполнить блок «6. Политики» из supabase.sql прежней версии
-- (docs_update и docs_delete с одним условием public.can_write(coll, id, data->>'type')).
begin;
drop policy if exists docs_update on public.docs;
drop policy if exists docs_delete on public.docs;

create policy docs_update on public.docs for update to authenticated
  using (public.can_write(coll, id, data->>'type')
         and not (coll = 'ops' and public.my_role() = 'seller' and data->>'type' <> 'shift'))
  with check (public.can_write(coll, id, data->>'type')
         and not (coll = 'ops' and public.my_role() = 'seller' and data->>'type' <> 'shift'));

create policy docs_delete on public.docs for delete to authenticated
  using (public.can_write(coll, id, data->>'type')
         and not (coll = 'ops' and public.my_role() = 'seller'));
commit;
