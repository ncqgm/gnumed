-- ==============================================================
-- GNUmed database schema change script
--
-- License: GPL v2 or later
-- Author: karsten.hilbert@gmx.net
--
-- ==============================================================
\set ON_ERROR_STOP 1
--set default_transaction_read_only to off;

set check_function_bodies to on;

-- --------------------------------------------------------------
drop function if exists dem.get_person_duplicates(IN _dob timestamp with time zone, IN _lastnames text, IN _firstnames text, IN _gender text, IN _comment text, OUT _existing_identities integer[]) cascade;

create function dem.get_person_duplicates(IN _dob timestamp with time zone, IN _lastnames text, IN _firstnames text, IN _gender text, IN _comment text, OUT _existing_identities integer[])
	language 'plpgsql'
	as '
BEGIN
	SELECT coalesce (
		array_agg(pk_identity),
		ARRAY[]::integer[]
	)
	INTO _existing_identities FROM
		dem.v_person_names d_vpn
			JOIN dem.identity d_i ON (d_i.pk = d_vpn.pk_identity)
	WHERE
		-- same firstname
		lower(d_vpn.firstnames) IS NOT DISTINCT FROM lower(_firstnames)
			AND
		-- same lastname
		lower(d_vpn.lastnames) IS NOT DISTINCT FROM lower(_lastnames)
			AND
		-- same gender
		lower(d_i.gender) IS NOT DISTINCT FROM lower(_gender)
			AND
		-- same dob (day)
		date_trunc(''day'', d_i.dob) IS NOT DISTINCT FROM date_trunc(''day'', _dob)
			AND
		-- same discriminator
		lower(d_i.comment) IS NOT DISTINCT FROM lower(_comment)
	;
END;';

comment on function dem.get_person_duplicates(IN _dob timestamp with time zone, IN _lastnames text, IN _firstnames text, IN _gender text, IN _comment text, OUT _existing_identities integer[]) is
	'Look for persons matching (dob [day level], firstnames [case insensitive], lastnames [case insensitive], gender [case insensitive], comment [case insensitive])';

-- --------------------------------------------------------------
drop function if exists staging.deduplicate_named_identities() cascade;

create function staging.deduplicate_named_identities()
	returns void
	language 'plpgsql'
	as '
DECLARE
	__SQL text;
	__dupes_by_pk_identity int[];
BEGIN
	__SQL := ''
		-- must look at ALL names (active and inactive, of deleted
		-- identities, too) because that is what the trigger below
		-- checks, dem.v_all_persons only lists active names
		select dupes_by_pk_identity from (
			select
				count(distinct d_n.id_identity) as dupe_count,
				array_agg(distinct d_n.id_identity) as dupes_by_pk_identity
			from dem.names d_n
				join dem.identity d_i on (d_i.pk = d_n.id_identity)
			group by
				lower(d_n.lastnames),
				lower(d_n.firstnames),
				lower(d_i.gender),
				date_trunc(''''day'''', d_i.dob),
				lower(d_i.comment)
		) as dupes
		where dupe_count > 1;
	'';
	FOR __dupes_by_pk_identity IN
		EXECUTE __SQL
	LOOP
		RAISE NOTICE ''found dupe (dem.identity.pk): %'', __dupes_by_pk_identity;
		update
			dem.identity
		set
			comment = coalesce(comment, '''') || '' ['' || timeofday() || '']''
		where
			pk = ANY(__dupes_by_pk_identity)
		;
	END LOOP;
	RAISE NOTICE ''done'';
END;';

select staging.deduplicate_named_identities();

drop function if exists staging.deduplicate_named_identities() cascade;

-- --------------------------------------------------------------
drop function if exists dem.assert_unique_named_identity() cascade;
drop function if exists dem.trf_assert_unique_named_identity() cascade;

-- create function and trigger
create function dem.trf_assert_unique_named_identity()
	returns trigger
	language 'plpgsql'
	as '
DECLARE
	_identity_row record;
	_names_pks integer[];
	_names_row record;
	_other_identities integer[];
BEGIN
	-- trigger fired on dem.identity: get corresponding dem.names row
	if TG_TABLE_NAME = ''identity'' then
		_identity_row := NEW;
		select array_agg(id) into _names_pks from dem.names where id_identity = NEW.pk;
	-- trigger fired on dem.names: get corresponding dem.identity row
	else
		select * into _identity_row from dem.identity where pk = NEW.id_identity;
		select ARRAY[NEW.id] into _names_pks;
	end if;

	-- loop over names rows belonging to identity
	FOR _names_row IN
		SELECT * FROM dem.names
		WHERE id = ANY(_names_pks)
	LOOP
		-- there must not be any combination of identical
		-- 	(dob, firstname, lastname, identity.comment)
		-- so, look for clashing rows
		SELECT dem.get_person_duplicates (
			_identity_row.dob,
			_names_row.lastnames,
			_names_row.firstnames,
			_identity_row.gender,
			_identity_row.comment
		) INTO _other_identities;
		IF coalesce(array_length(_other_identities, 1), 0) = 0 THEN
			-- no dupes found for this name, happens on INSERT
			CONTINUE;
		END IF;
		IF _other_identities <@ ARRAY[_identity_row.pk] THEN
			-- no real dupes found, only found existing record, happens on UPDATE
			-- (do not rely on array order: [1] may or may not be ourselves)
			CONTINUE;
		END IF;
		RAISE EXCEPTION
			''[dem.assert_unique_named_identity] % on %.%: More than one person with (firstnames=%), (lastnames=%), (dob=%), (gender=%), (comment=%): % & %'',
				TG_OP,
				TG_TABLE_SCHEMA,
				TG_TABLE_NAME,
				_names_row.firstnames,
				_names_row.lastnames,
				_identity_row.dob,
				_identity_row.gender,
				_identity_row.comment,
				_identity_row.pk,
				_other_identities
			USING ERRCODE = ''unique_violation''
		;
		-- technically superfluous because of the RAISE ...
		RETURN NULL;
	END LOOP;
	RETURN NEW;
END;';

comment on function dem.trf_assert_unique_named_identity() is
	'Ensures unique(identity.dob, names.firstnames, names.lastnames, identity.gender, identity.comment)';

-- --------------------------------------------------------------
-- create trigger on dem.identity
--create constraint trigger tr_ins_upd_d_i_assert_unique_named_identity
create trigger tr_ins_upd_d_i_assert_unique_named_identity
	before insert or update on
		dem.identity
	for
		each row
	execute procedure
		dem.trf_assert_unique_named_identity();

-- create trigger on dem.names
--create constraint trigger tr_ins_upd_d_n_assert_unique_named_identity
create trigger tr_ins_upd_d_n_assert_unique_named_identity
	before insert or update on
		dem.names
	for
		each row
	execute procedure
		dem.trf_assert_unique_named_identity();

-- --------------------------------------------------------------
select gm.log_script_insertion('v23-dem-unique_named_identity.sql', '23.0');
