import Ledger
import FleetCapacity

set_option warningAsError true

namespace RelayConservation
open «hirsel.ai/packet_relay_service».packet_relay_service

-- The two effects of a successful transition are its next durable candidate
-- and its exact observation. Refusal returns neither to the commit site.
abbrev Transition := Hirsel.Prog Unit Refusal (Journal × PoolDelta)

def Accepted (m : Transition) (t : Journal) (d : PoolDelta) : Prop :=
  Hirsel.run m () = (.ok (.ok (t, d)), ())

def amount (o : Option Debit) : Nat := match o with
  | none => 0
  | some d => d.units.toNat

def Accounted (j : Journal) : Prop :=
  j.balance.available.toNat + j.balance.reserved.toNat + j.balance.spent.toNat +
    j.balance.stranded.toNat = j.balance.funded.toNat ∧
  j.balance.reserved.toNat = amount j.control + amount j.bulk

def totals (j : Journal) : FleetCapacity.Balance :=
  ⟨j.balance.available.toNat, j.balance.reserved.toNat, j.balance.spent.toNat, j.balance.stranded.toNat⟩

def bucket : State → FleetCapacity.Bucket
  | .Available => .available
  | .Reserved => .reserved
  | .Spent => .spent
  | .Stranded => .stranded

def project (d : PoolDelta) : FleetCapacity.PoolDelta UInt64 :=
  ⟨d.reservation_id, bucket d.from_state, bucket d.to_state, d.units.toNat⟩

def Conserves (j t : Journal) (d : PoolDelta) : Prop :=
  t.balance.pool = j.balance.pool ∧ d.pool = j.balance.pool ∧
  t.balance.funded = j.balance.funded ∧ t.boot = j.boot ∧
  FleetCapacity.applyDelta (totals j) (project d) = totals t ∧ Accounted t

private theorem sub_exact {a b c : UInt64} (h : Hirsel.int.checked_sub a b = some c) :
    c.toNat + b.toNat = a.toNat := by
  unfold Hirsel.int.checked_sub at h
  split at h
  · cases h
    rename_i le
    simp only [Hirsel.Width.toNat, Hirsel.Width.ofNat] at le ⊢
    rw [UInt64.toNat_ofNat_of_lt' (Nat.lt_of_le_of_lt (Nat.sub_le _ _) a.toNat_lt)]
    omega
  · cases h

def other : Class → Class
  | .Control => .Bulk
  | .Bulk => .Control

theorem debit_preserves {j t : Journal} {d : PoolDelta} {c : Class} {n : UInt64}
    (inv : Accounted j) (h : Accepted (debit j c n) t d) :
    Conserves j t d ∧ t.serial.toNat = j.serial.toNat + 1 ∧
    d = ⟨j.balance.pool, t.serial, .Available, .Reserved, n, .Hold⟩ ∧
    held t (other c) = held j (other c) ∧ held j c = none ∧ held t c = some ⟨t.serial, n⟩ ∧ n ≠ 0 := by
  simp [Accepted, debit] at h
  split at h
  · rename_i empty
    split at h
    · cases h
    rename_i ok
    split at h
    case h_2 => simp at h
    rename_i id sid
    split at h
    case h_2 => simp at h
    rename_i free sf
    split at h
    case h_2 => simp at h
    rename_i pending sp
    have serial := Hirsel.int.checked_add_u64 sid
    have avail := sub_exact sf
    have reserve := Hirsel.int.checked_add_u64 sp
    simp [moved] at h
    obtain ⟨rfl, rfl⟩ := h
    cases c <;> simp [held] at empty <;>
      simp [empty, Conserves, Accounted, FleetCapacity.applyDelta, FleetCapacity.credit,
      totals, project, bucket, other, held, amount] at * <;> refine ⟨?_, serial, ok.1⟩ <;> omega
  · cases h

def target : Cause → State
  | .Cancel => .Available
  | .Forward => .Spent
  | .Crash => .Stranded
  | .Hold => .Reserved

theorem settle_preserves {j t : Journal} {d : PoolDelta} {c : Class} {id : UInt64} {why : Cause}
    (inv : Accounted j) (h : Accepted (settle j c id why) t d) :
    Conserves j t d ∧ t.serial = j.serial ∧ why ≠ .Hold ∧
    d = ⟨j.balance.pool, id, .Reserved, target why, d.units, why⟩ ∧
    held t (other c) = held j (other c) ∧ held j c = some ⟨id, d.units⟩ ∧ held t c = none := by
  simp [Accepted, settle] at h
  split at h
  case h_2 => simp at h
  rename_i item existing
  simp at h
  split at h
  · cases h
  rename_i ok
  simp at ok
  obtain ⟨matchId, notHold⟩ := ok
  subst id
  split at h
  case h_2 => simp at h
  rename_i free sf
  split at h
  case h_2 => simp at h
  rename_i paid ss
  split at h
  case h_2 => simp at h
  rename_i lost sl
  split at h
  case h_2 => simp at h
  rename_i pending sp
  have avail := Hirsel.int.checked_add_u64 sf
  have spent := Hirsel.int.checked_add_u64 ss
  have stranded := Hirsel.int.checked_add_u64 sl
  have reserve := sub_exact sp
  simp [moved] at h
  obtain ⟨rfl, rfl⟩ := h
  cases why <;> cases c <;> simp [held] at existing <;>
    simp [existing, Conserves, Accounted, FleetCapacity.applyDelta, FleetCapacity.credit,
      totals, project, bucket, target, other, held, amount] at * <;> omega

-- Even with a live successor in this class, cancellation must match its ID.
theorem stale_cancel (j : Journal) (c : Class) (id : UInt64)
    (stale : ∀ x, held j c = some x → x.id ≠ id) :
    Hirsel.run (settle j c id .Cancel) () = (.ok (.error .Stale), ()) := by
  cases h : held j c with
  | none => simp [settle, h]
  | some x => simp [settle, h, stale x h]

theorem overdraft (j : Journal) (c : Class) (n : UInt64)
    (empty : held j c = none) (over : j.balance.available < n) :
    Hirsel.run (debit j c n) () = (.ok (.error .Exhausted), ()) := by
  simp [debit, empty, over]

-- A refusal or a discarded candidate contributes no transition. A boot
-- increment after the crash settlements leaves the projected state unchanged.
inductive Trace (start : Journal) : List PoolDelta → Journal → Prop where
  | initial : Trace start [] start
  | reserve {ds j t d c n} : Trace start ds j → Accepted (debit j c n) t d →
      Trace start (ds ++ [d]) t
  | resolve {ds j t d c id why} : Trace start ds j → Accepted (settle j c id why) t d →
      Trace start (ds ++ [d]) t
  | restart {ds j boot} : Trace start ds j → Trace start ds { j with boot := boot }

def Reconciles (start : Journal) (ds : List PoolDelta) (j : Journal) : Prop :=
  Accounted j ∧ j.balance.funded = start.balance.funded ∧ j.balance.pool = start.balance.pool ∧
  (ds.map project).foldl FleetCapacity.applyDelta (totals start) = totals j

private theorem extend {start j t : Journal} {ds : List PoolDelta} {d : PoolDelta}
    (prior : Reconciles start ds j) (step : Conserves j t d) :
    Reconciles start (ds ++ [d]) t := by
  obtain ⟨_, fund, pool, history⟩ := prior
  obtain ⟨same, _, fixed, _, delta, balance⟩ := step
  exact ⟨balance, fixed.trans fund, same.trans pool,
    by rw [List.map_append, List.foldl_append, history]; exact delta⟩

theorem conservation {start j : Journal} {ds : List PoolDelta}
    (initial : Accounted start) (trace : Trace start ds j) : Reconciles start ds j := by
  induction trace with
  | initial => exact ⟨initial, rfl, rfl, rfl⟩
  | reserve _ step ih => exact extend ih (debit_preserves ih.1 step).1
  | resolve _ step ih => exact extend ih (settle_preserves ih.1 step).1
  | restart _ ih => exact ih

-- A retired ID cannot reappear in its cell after arbitrary later successful
-- transitions, including restart. This uses the checked, increasing serial.
def Retired (j : Journal) (c : Class) (id : UInt64) : Prop :=
  id.toNat ≤ j.serial.toNat ∧ ∀ x, held j c = some x → x.id ≠ id

theorem no_replay {start j : Journal} {ds : List PoolDelta} {c : Class} {id : UInt64}
    (initial : Accounted start) (retired : Retired start c id) (trace : Trace start ds j) :
    Retired j c id := by
  induction trace with
  | initial => exact retired
  | @reserve ds before after d k n prior step ih =>
    obtain ⟨_, fresh, _, unchanged, _, assigned, _⟩ :=
      debit_preserves (conservation initial prior).1 step
    obtain ⟨bound, absent⟩ := ih
    refine ⟨by omega, ?_⟩
    by_cases same : c = k
    · subst k
      intro x hx
      rw [assigned] at hx
      cases hx
      intro eq
      change after.serial = id at eq
      rw [eq] at fresh
      omega
    · have diff : c = other k := by cases c <;> cases k <;> first | rfl | exact False.elim (same rfl)
      rw [diff, unchanged, ← diff]
      exact absent
  | @resolve ds before after d k x why prior step ih =>
    obtain ⟨_, serial, _, _, unchanged, _, cleared⟩ :=
      settle_preserves (conservation initial prior).1 step
    refine ⟨by rw [serial]; exact ih.1, ?_⟩
    by_cases same : c = k
    · simp [same, cleared]
    · have diff : c = other k := by cases c <;> cases k <;> first | rfl | exact False.elim (same rfl)
      rw [diff, unchanged, ← diff]
      exact ih.2
  | restart _ ih => exact ih

theorem serial_monotone {start j : Journal} {ds : List PoolDelta}
    (initial : Accounted start) (trace : Trace start ds j) :
    start.serial.toNat ≤ j.serial.toNat := by
  induction trace with
  | initial => exact Nat.le_refl _
  | reserve prior step ih =>
    rw [(debit_preserves (conservation initial prior).1 step).2.1]
    omega
  | resolve prior step ih =>
    rw [(settle_preserves (conservation initial prior).1 step).2.1]
    exact ih
  | restart _ ih => exact ih

theorem settled_once {j reserved before after last : Journal} {c : Class}
    {n : UInt64} {hold release : PoolDelta} {prior subsequent : List PoolDelta} {why : Cause}
    (initial : Accounted j) (reserve : Accepted (debit j c n) reserved hold)
    (between : Trace reserved prior before)
    (resolve : Accepted (settle before c hold.reservation_id why) after release)
    (later : Trace after subsequent last) :
    Hirsel.run (settle last c hold.reservation_id .Cancel) () = (.ok (.error .Stale), ()) := by
  obtain ⟨live, _, issued, _⟩ := debit_preserves initial reserve
  have inv := live.2.2.2.2.2
  obtain ⟨paid, serial, _, _, _, _, cleared⟩ :=
    settle_preserves (conservation inv between).1 resolve
  have retired : Retired after c hold.reservation_id := by
    refine ⟨?_, by simp [cleared]⟩
    rw [issued, serial]
    exact serial_monotone inv between
  exact stale_cancel last c _ (no_replay paid.2.2.2.2.2 retired later).2

#print axioms settled_once
#print axioms conservation
#print axioms stale_cancel
#print axioms overdraft

end RelayConservation
