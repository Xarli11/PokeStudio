create schema if not exists chk;
create or replace view chk.facts as
 select 'ability' t, concat_ws('|',f.slug,a.slug,x.slot,x.is_hidden) v from pokemon_form_ability x join pokemon_form f on f.id=x.pokemon_form_id join ability a on a.id=x.ability_id
 union all select 'evolution', concat_ws('|',s1.slug,s2.slug,(to_jsonb(e)-'id'-'created_at'-'from_species_id'-'to_species_id')::text) from species_evolution e join species s1 on s1.id=e.from_species_id join species s2 on s2.id=e.to_species_id
 union all select 'stat', concat_ws('|',m.slug,x.stat,x.change,x.sort_order) from move_stat_change x join move m on m.id=x.move_id
 union all select 'learnset', concat_ws('|',f.slug,m.slug,v.slug,x.learn_method,x.level,coalesce(x.sort_order::text,'-')) from pokemon_form_move x join pokemon_form f on f.id=x.pokemon_form_id join move m on m.id=x.move_id join version_group v on v.id=x.version_group_id
 union all select 'machine', concat_ws('|',m.slug,v.slug,x.item_slug) from machine x join move m on m.id=x.move_id join version_group v on v.id=x.version_group_id;
create or replace view chk.parents as
 select 'species' t,(to_jsonb(x)-'id'-'created_at')::text v from species x union all select 'form',s.slug||(to_jsonb(x)-'id'-'created_at'-'species_id')::text from pokemon_form x join species s on s.id=x.species_id
 union all select 'abilities',(to_jsonb(x)-'id'-'created_at')::text from ability x union all select 'move',(to_jsonb(x)-'id'-'created_at')::text from move x
 union all select 'version',(to_jsonb(x)-'id'-'created_at')::text from version_group x union all select 'method',(to_jsonb(x)-'created_at')::text from move_learn_method x
 union all select 'nature',(to_jsonb(x)-'id'-'created_at')::text from nature x union all select 'item',(to_jsonb(x)-'id'-'created_at')::text from item x
 union all select 'machine_ext',external_id from machine;
create or replace view chk.digest as select t,count(*) n,count(*)-count(distinct v) dup,md5(string_agg(v,E'\n' order by v collate "C")) md5 from (select * from chk.facts union all select * from chk.parents) z group by t;
create or replace view chk.rowids as select md5(string_agg(k,'' order by k collate "C")) md5 from (select 'l'||id||created_at k from pokemon_form_move union all select 'm'||id||created_at from machine union all select 'e'||id||created_at from species_evolution union all select 'a'||id||created_at from pokemon_form_ability union all select 's'||id||created_at from move_stat_change) z;
