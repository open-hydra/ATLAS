!> Cut overlap of the blocks of a mesh (BC 105/106, the cut file): the faces declared chimera-cut are paired with
!> the block their ghost cells lie in, the finer block of each pair owns the overlap and cuts the other
!> (cut_overlap_mod), the facelets become 105 (the owner's, filled from the cut block) and 106 (the cut block's,
!> filled from the owner), and every phase holding a pair gets <prefix>cut.txt with the cut cells, their open faces,
!> the pieces of the owner's faces and the retired cells. Every rule is checked before anything is stored: a failed
!> check stops BCB naming the block, face or cell. Block numbers in the messages are the deck's.
module bc_cut_mod
  use bc_block_mod,     only: BC_block
  use phase_mod,        only: phase_t
  use grid_mod,         only: mesh_cfg, fmn2ijk
  use intersection_mod, only: hexCentroid24
  use cut_overlap_mod
  use bc_names_mod,     only: MARKER_ChimCut
  use global_mod,       only: outpath
  implicit none
  private
  public :: check_overset_kinds, cut_overlap_wrapper, write_cut

  type :: pair_t
    integer :: H = 0, G = 0                ! owner and cut block (deck numbers)
    real(8) :: ratio = 0.d0, rmax = 0.d0   ! mean and largest h_H/h_G over H's 105 facelets
    integer :: ncoarse = 0, n105 = 0       ! facelets with h_H/h_G > 1.01, and all of them
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    integer, allocatable :: gid(:)         ! mesh-wide id of each group of the pair
  end type pair_t

  type(pair_t), allocatable, save :: pairs(:)

contains

  ! ---------------------------------------------------------------------------------------------------- helpers

  logical function is_cut_facelet(b, f, m, n)
    type(BC_block), intent(in) :: b
    integer, intent(in) :: f, m, n
    is_cut_facelet = trim(b%face(f)%center(m,n)%bc%definition) == trim(MARKER_ChimCut)
  end function is_cut_facelet

  logical function has_cut_face(blk)
    type(BC_block), intent(in) :: blk(:)
    integer :: b, f, m, n
    has_cut_face = .false.
    do b = 1, size(blk)
      do f = 1, blk(b)%nfaces
        do n = 1, blk(b)%face(f)%Nn
          do m = 1, blk(b)%face(f)%Nm
            if (is_cut_facelet(blk(b), f, m, n)) then
              has_cut_face = .true.
              return
            endif
          enddo
        enddo
      enddo
    enddo
  end function has_cut_face

  ! Cell behind facelet (m, n) of face f, and the ghost cell of layer l beyond it
  subroutine facelet_ghost(b, f, m, n, l, inner, ghost)
    type(BC_block), intent(in) :: b
    integer, intent(in) :: f, m, n, l
    integer, intent(out) :: inner(3), ghost(3)
    call fmn2ijk(f, m, n, b%dim(1), b%dim(2), b%dim(3), inner(1), inner(2), inner(3))
    ghost = inner
    select case (f)
    case (1); ghost(1) = inner(1) - l
    case (2); ghost(1) = inner(1) + l
    case (3); ghost(2) = inner(2) - l
    case (4); ghost(2) = inner(2) + l
    case (5); ghost(3) = inner(3) - l
    case default; ghost(3) = inner(3) + l
    end select
  end subroutine facelet_ghost

  function x24_of(b, ijk) result(x)
    type(BC_block), intent(in) :: b
    integer, intent(in) :: ijk(3)
    real(8) :: x(3), v
    call hexCentroid24(cell_nodes(b, ijk(1), ijk(2), ijk(3)), v, x)
  end function x24_of

  ! x in ES9.2 without its leading blank
  function es92(x) result(s)
    real(8), intent(in) :: x
    character(len=:), allocatable :: s
    character(len=9) :: w
    write(w,'(ES9.2)') x
    s = trim(adjustl(w))
  end function es92

  ! a ratio of cell sizes: four decimals, F6.4 below 10 (as 0.7500), every digit from 10 on
  function ratio4(x) result(s)
    real(8), intent(in) :: x
    character(len=:), allocatable :: s
    character(len=40) :: w
    if (abs(x) < 9.99995d0) then
      write(w,'(F6.4)') x
    else
      write(w,'(F0.4)') x
    endif
    s = trim(adjustl(w))
  end function ratio4

  function phase_names(b) result(s)
    type(BC_block), intent(in) :: b
    character(len=600) :: s
    integer :: p
    s = ''
    do p = 1, size(b%associated_phase)
      if (p == 1) then
        s = trim(b%associated_phase(p)%name)
      else
        s = trim(s)//' '//trim(b%associated_phase(p)%name)
      endif
    enddo
  end function phase_names

  logical function solves(b, name)
    type(BC_block), intent(in) :: b
    character(len=*), intent(in) :: name
    integer :: p
    solves = .false.
    do p = 1, size(b%associated_phase)
      if (trim(b%associated_phase(p)%name) == trim(name)) solves = .true.
    enddo
  end function solves

  ! the id a facelet is written with in its first phase's file (as the writers choose it)
  integer function record_id(bc)
    use bc_mod, only: bc_t
    type(bc_t), intent(in) :: bc
    record_id = bc%gp_id
    if (record_id == 0) record_id = bc%ig_id
    if (record_id == 0) record_id = bc%sp_id
    if (record_id == 0 .and. allocated(bc%dp)) then
      if (size(bc%dp) > 0) record_id = bc%dp(1)%id
    endif
  end function record_id

  ! Face f (1 to 6) of the cell inner of the cut block of r is listed in the FACES of the cut (its open part is not the
  ! whole face)
  logical function listed_face(r, f, inner)
    type(cut_result_t), intent(in) :: r
    integer, intent(in) :: f, inner(3)
    integer :: key(4), e
    key = [(f + 1)/2, inner]
    if (mod(f, 2) == 1) key(key(1) + 1) = key(key(1) + 1) - 1
    listed_face = .false.
    do e = 1, r%nface
      if (all(r%fkey(:,e) == key)) then
        listed_face = .true.
        return
      endif
    enddo
  end function listed_face

  subroutine refuse(text)
    character(len=*), intent(in) :: text
    write(*,'(A)') trim(text)
    stop 1
  end subroutine refuse

  ! Donor lines in (k, j, i) order, as the lines of a 102 record
  subroutine sort_donors(fl)
    type(cut_fill_t), intent(inout) :: fl
    integer :: a, b, td(3)
    real(8) :: tw
    do a = 2, fl%n
      td = fl%d(:,a)
      tw = fl%w(a)
      b = a - 1
      do while (b >= 1)
        if (.not. kji_after(fl%d(:,b), td)) exit
        fl%d(:,b+1) = fl%d(:,b)
        fl%w(b+1) = fl%w(b)
        b = b - 1
      enddo
      fl%d(:,b+1) = td
      fl%w(b+1) = tw
    enddo
  end subroutine sort_donors

  ! (k, j, i) order: true when a comes after b
  pure logical function kji_after(a, b)
    integer, intent(in) :: a(3), b(3)
    if (a(3) /= b(3)) then
      kji_after = a(3) > b(3)
    elseif (a(2) /= b(2)) then
      kji_after = a(2) > b(2)
    else
      kji_after = a(1) > b(1)
    endif
  end function kji_after

  ! lexicographic order of two keys: true when a comes after b
  pure logical function key_after(a, b)
    integer, intent(in) :: a(:), b(:)
    integer :: q
    key_after = .false.
    do q = 1, size(a)
      if (a(q) /= b(q)) then
        key_after = a(q) > b(q)
        return
      endif
    enddo
  end function key_after

  ! ------------------------------------------------------------------------------------------------- pre-check

  ! Before any search: a mesh with chimera-cut faces is written for one grid level and is not 1-D
  subroutine check_overset_kinds(blk, mg_levels)
    type(BC_block), intent(in) :: blk(:)
    integer, intent(in) :: mg_levels
    character(len=300) :: t
    integer :: b, f, m, n
    if (.not. has_cut_face(blk)) return
    if (mg_levels > 1) then
      write(t,'(A,I0,A)') '[ERROR] chimera-cut: MG-levels = ', mg_levels, ' in [ATLAS-Parameters]: a mesh with '// &
        'chimera-cut faces is written for one grid level (set MG-levels = 1)'
      call refuse(t)
    endif
    if (mesh_cfg%meshType == -1 .or. mesh_cfg%meshType == 1) then
      do b = 1, size(blk)
        do f = 1, blk(b)%nfaces
          do n = 1, blk(b)%face(f)%Nn
            do m = 1, blk(b)%face(f)%Nm
              if (is_cut_facelet(blk(b), f, m, n)) then
                write(t,'(A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', b, ' face ', f, &
                  ': a 1-D mesh has no cut-overlap'
                call refuse(t)
              endif
            enddo
          enddo
        enddo
      enddo
    endif
  end subroutine check_overset_kinds

  ! ---------------------------------------------------------------------------------------------------- driver

  ! The pairs of the mesh, their cut, the records 105/106 and their donors (level 1; the pre-check refused others)
  subroutine cut_overlap_wrapper(blk, phase, level, mg_levels)
    type(BC_block), intent(inout) :: blk(:)
    type(phase_t), intent(in) :: phase(:)
    integer, intent(in) :: level, mg_levels
    type(box_hash_t), allocatable :: hin(:)
    real(8), allocatable :: hmin(:), xmax(:)      ! smallest cell size, largest |coordinate| of each block
    integer, allocatable :: home(:,:,:,:)      ! (f, m, n, b): block holding the ghost-1 x24 of a chimera-cut facelet
    logical, allocatable :: paired(:,:)
    integer :: nb, b, c, f, m, n, inner(3), ghost(3), ijk(3), nhit, hit(2), np, p, nbad, mm, nn, e, three(3)
    real(8) :: x(3), snap
    logical :: found
    character(len=600) :: t

    if (allocated(pairs)) deallocate(pairs)
    allocate(pairs(0))
    if (level > 1 .or. mg_levels > 1) return
    if (.not. has_cut_face(blk)) return
    nb = size(blk)
    allocate(hin(nb), hmin(nb), xmax(nb))
    do b = 1, nb
      call build_cell_hash(blk(b), [1,1,1], blk(b)%dim, hin(b))
      call block_scales(blk(b), hmin(b), xmax(b))
    enddo
    mm = 1
    nn = 1
    do b = 1, nb
      do f = 1, blk(b)%nfaces
        mm = max(mm, blk(b)%face(f)%Nm)
        nn = max(nn, blk(b)%face(f)%Nn)
      enddo
    enddo
    allocate(home(6, mm, nn, nb), paired(nb, nb))
    home = 0
    paired = .false.

    ! every chimera-cut facelet: the other block holding its ghost-1 x24
    do b = 1, nb
      do f = 1, blk(b)%nfaces
        nbad = 0
        do n = 1, blk(b)%face(f)%Nn
          do m = 1, blk(b)%face(f)%Nm
            if (.not. is_cut_facelet(blk(b), f, m, n)) cycle
            call facelet_ghost(blk(b), f, m, n, 1, inner, ghost)
            x = x24_of(blk(b), ghost)
            nhit = 0
            do c = 1, nb
              if (c == b) cycle
              snap = pair_snap(hmin(b), hmin(c), xmax(b), xmax(c))
              call locate_point(blk(c), hin(c), x, snap, ijk, found)
              if (.not. found) cycle
              nhit = nhit + 1
              if (nhit <= 2) hit(nhit) = c
            enddo
            if (nhit == 0) then
              nbad = nbad + 1
            elseif (nhit > 1) then
              three = [b, hit(1), hit(2)]
              call sort3(three)
              write(t,'(A,I0,A,I0,A,I0,A,3(ES14.7,A))') '[ERROR] chimera-cut: blocks ', three(1), ', ', three(2), &
                ', ', three(3), ' overlap at one point (', x(1), ', ', x(2), ', ', x(3), &
                '): three-block cut overlaps are not supported'
              call refuse(t)
            else
              home(f, m, n, b) = hit(1)
              paired(min(b, hit(1)), max(b, hit(1))) = .true.
            endif
          enddo
        enddo
        if (nbad > 0) then
          write(t,'(A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', b, ' face ', f, ': ', nbad, &
            ' facelets lie in no other block (a chimera-cut face must lie inside the block it overlaps; on the '// &
            'outer boundary of the mesh give it its physical type)'
          call refuse(t)
        endif
      enddo
    enddo

    ! phases of each pair
    do b = 1, nb
      do c = b + 1, nb
        if (.not. paired(b, c)) cycle
        call check_phases(b, c)
      enddo
    enddo

    ! owner and records of each pair, faces inside the other block; pairs ordered by (H, G)
    np = count(paired)
    deallocate(pairs)
    allocate(pairs(np))
    p = 0
    do b = 1, nb
      do c = b + 1, nb
        if (.not. paired(b, c)) cycle
        p = p + 1
        call owner_and_records(b, c, pairs(p))
      enddo
    enddo
    call order_pairs()
    ! one overset coupling per phase
    call check_one_coupling()
    ! the cut
    do p = 1, size(pairs)
      call cut_one(pairs(p))
    enddo
    ! across pairs
    call check_across_pairs()
    ! the boundary records the solvers refuse on the cut region
    call check_cut_region()
    ! two lines per pair, and the warnings
    do p = 1, size(pairs)
      associate (q => pairs(p))
        write(*,'(A,I0,A,I0,3A,I0,A,I0,A,I0,A,I0,A)') '[LOG] chimera-cut: block ', q%H, &
          ' owns its overlap with block ', q%G, ' (h ratio ', ratio4(q%ratio), '): ', count(q%res%cls == 1), &
          ' cut, ', count(q%res%cls == 2), ' retired cells, ', q%res%npc, ' pieces, ', q%res%ngroup, ' groups'
        write(*,'(A,I0,A,I0,5A)') '[LOG] chimera-cut: blocks ', q%H, ' and ', q%G, ': snap ', es92(q%res%snap), &
          ' m, ru ', es92(q%res%ru), ' (the factor of the round-off tolerances of the cut)'
        if (q%ncoarse > 0) write(*,'(A,I0,A,I0,A,I0,A,I0,A,I0,3A)') '[WARNING] chimera-cut: block ', q%H, &
          ' owns its overlap with block ', q%G, ' but is coarser than block ', q%G, ' on ', q%ncoarse, ' of ', &
          q%n105, ' cut facelets (h ratio up to ', ratio4(q%rmax), '): second order is not guaranteed there'
        if (q%ratio < 0.625d0) write(*,'(A,I0,A,I0,3A)') '[WARNING] chimera-cut: block ', q%H, &
          ' is finer than block ', q%G, ' by a ratio ', ratio4(q%ratio), &
          ' at the cut: ratios below 0.625 were not verified'
      end associate
    enddo
    ! group ids over the mesh, records and donors
    call number_groups()
    do p = 1, size(pairs)
      do e = 1, pairs(p)%res%n105
        call sort_donors(pairs(p)%res%f105(e))
        call store_fill(pairs(p)%H, pairs(p)%G, pairs(p)%res%f105(e), 105)
      enddo
      do e = 1, pairs(p)%res%n106
        call sort_donors(pairs(p)%res%f106(e))
        call store_fill(pairs(p)%G, pairs(p)%H, pairs(p)%res%f106(e), 106)
      enddo
      do e = 1, pairs(p)%res%nret
        call sort_donors(pairs(p)%res%ret(e))
      enddo
    enddo

  contains

    pure subroutine sort3(v)
      integer, intent(inout) :: v(3)
      integer :: a, b, s
      do a = 1, 2
        do b = 1, 3 - a
          if (v(b) > v(b+1)) then
            s = v(b); v(b) = v(b+1); v(b+1) = s
          endif
        enddo
      enddo
    end subroutine sort3

    ! a pair solves one set of phases, and at least one phase of either block
    subroutine check_phases(a, o)
      integer, intent(in) :: a, o
      integer :: f, m, n, pp, s, x, y
      logical :: any_common, same
      any_common = .false.
      do pp = 1, size(blk(a)%associated_phase)
        if (solves(blk(o), blk(a)%associated_phase(pp)%name)) any_common = .true.
      enddo
      if (.not. any_common) then
        do s = 1, 2
          x = merge(a, o, s == 1)
          y = merge(o, a, s == 1)
          do f = 1, blk(x)%nfaces
            do n = 1, blk(x)%face(f)%Nn
              do m = 1, blk(x)%face(f)%Nm
                if (home(f, m, n, x) /= y) cycle
                write(t,'(A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', x, ' face ', f, ' overlaps block ', y, &
                  ', which solves none of its phases: between two phases declare the face chimera (BC 104)'
                call refuse(t)
              enddo
            enddo
          enddo
        enddo
      endif
      same = size(blk(a)%associated_phase) == size(blk(o)%associated_phase)
      do pp = 1, size(blk(a)%associated_phase)
        if (.not. solves(blk(o), blk(a)%associated_phase(pp)%name)) same = .false.
      enddo
      do pp = 1, size(blk(o)%associated_phase)
        if (.not. solves(blk(a), blk(o)%associated_phase(pp)%name)) same = .false.
      enddo
      if (.not. same) then
        write(t,'(A,I0,A,I0,A)') '[ERROR] chimera-cut: blocks ', a, ' and ', o, &
          ' overlap through chimera-cut but solve different phases ('//trim(phase_names(blk(a)))//' / '// &
          trim(phase_names(blk(o)))//'): both blocks of a cut-overlap solve the same phases'
        call refuse(t)
      endif
    end subroutine check_phases

    ! the owner (the smaller mean cell size, the lower block within 1 %), the 105 and 106 facelets, and no other
    ! facelet of either block strictly inside the other
    subroutine owner_and_records(a, o, q)
      integer, intent(in) :: a, o
      type(pair_t), intent(inout) :: q
      real(8) :: ha, ho
      integer :: H, G, f, m, n, nin, ijk(3), inner(3), ghost(3), side, xb, yb, typ, ncnt, id
      logical :: found
      snap = pair_snap(hmin(a), hmin(o), xmax(a), xmax(o))
      call owner_measure(blk, a, o, snap, ha, ho)
      if (abs(ha - ho) <= 0.01d0*min(ha, ho) .or. ha < ho) then
        H = a
        G = o
      else
        H = o
        G = a
      endif
      q%H = H
      q%G = G
      call masks(H, G, q%m105)
      call masks(G, H, q%m106)
      nin = 0
      do f = 1, 6
        if (allocated(q%m105(f)%m)) nin = nin + count(q%m105(f)%m)
      enddo
      if (nin == 0) then
        write(t,'(A,I0,3A,I0,3A,I0,A)') '[ERROR] chimera-cut: block ', G, ' (mean h ', &
          es92(merge(ha, ho, G == a)), ') lies wholly inside block ', H, ' (mean h ', es92(merge(ha, ho, H == a)), &
          ') and is coarser than the block around it: the finer block owns the overlap, so every cell of block ', &
          G, ' would be retired and solved nowhere'
        write(*,'(A)') trim(t)
        write(*,'(A,I0,A,I0,A)') '        refine block ', G, ' below the cell size of block ', H, &
          ', or couple the two blocks with chimera'
        stop 1
      endif
      do side = 1, 2
        xb = merge(H, G, side == 1)
        yb = merge(G, H, side == 1)
        do f = 1, blk(xb)%nfaces
          ncnt = 0
          typ = 0
          do n = 1, blk(xb)%face(f)%Nn
            do m = 1, blk(xb)%face(f)%Nm
              if (is_cut_facelet(blk(xb), f, m, n)) cycle
              id = record_id(blk(xb)%face(f)%center(m,n)%bc)
              if (id == 102) cycle              ! a chimera record: one overset coupling per phase
              call facelet_ghost(blk(xb), f, m, n, 1, inner, ghost)
              call locate_point(blk(yb), hin(yb), x24_of(blk(xb), ghost), snap, ijk, found)
              if (.not. found) cycle
              ncnt = ncnt + 1
              if (typ == 0) typ = id
            enddo
          enddo
          if (ncnt == 0) cycle
          if (typ == 100) then
            ! a connection or chimera facelet the searches left without a partner or donors
            write(t,'(A,I0,A,I0,A,I0,3A,I0,A)') '[ERROR] chimera-cut: block ', xb, ' face ', f, ': ', ncnt, &
              ' facelets declared ', trim(blk(xb)%face(f)%bc%name), ' found no partner or donor (BC 100) and lie '// &
              'strictly inside block ', yb, ': a face inside the other block of a cut-overlap pair is declared '// &
              'chimera-cut'
          elseif (typ == 101 .or. typ == 103 .or. typ == 104 .or. typ == 201) then
            write(t,'(A,I0,A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', xb, ' face ', f, ': ', ncnt, &
              ' facelets of the connection type ', typ, ' lie strictly inside block ', yb, ': neither block of a '// &
              'cut-overlap pair may have a connection or periodic face inside the other (an owner made of '// &
              'connected blocks is not supported in this version)'
          else
            write(t,'(A,I0,A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', xb, ' face ', f, ': ', ncnt, &
              ' facelets of type ', typ, ' lie strictly inside block ', yb, ': in a cut-overlap pair a physical '// &
              'boundary may lie in the overlap only where both blocks end on it (the same wall, inlet, outlet, '// &
              'symmetry or axis)'
          endif
          call refuse(t)
        enddo
      enddo
    end subroutine owner_and_records

    ! the cut of one pair, and the ratio of cell sizes at the cut: h of H's cell behind each 105 facelet over h of
    ! G's cell holding its ghost-1 x24
    subroutine cut_one(q)
      type(pair_t), intent(inout) :: q
      integer :: f, m, n, inner(3), ghost(3), ijk(3)
      real(8) :: rho
      logical :: found
      snap = pair_snap(hmin(q%H), hmin(q%G), xmax(q%H), xmax(q%G))
      call cut_pair(blk, q%H, q%G, q%m105, q%m106, snap, q%res)
      if (q%res%ierr /= 0) call refuse(q%res%msg)
      q%ratio = 0.d0
      q%rmax = 0.d0
      q%ncoarse = 0
      q%n105 = 0
      do f = 1, blk(q%H)%nfaces
        if (.not. allocated(q%m105(f)%m)) cycle
        do n = 1, blk(q%H)%face(f)%Nn
          do m = 1, blk(q%H)%face(f)%Nm
            if (.not. q%m105(f)%m(m,n)) cycle
            call facelet_ghost(blk(q%H), f, m, n, 1, inner, ghost)
            call locate_point(blk(q%G), hin(q%G), x24_of(blk(q%H), ghost), snap, ijk, found)
            rho = cell_size(blk(q%H), inner(1), inner(2), inner(3))/cell_size(blk(q%G), ijk(1), ijk(2), ijk(3))
            q%n105 = q%n105 + 1
            q%ratio = q%ratio + rho
            q%rmax = max(q%rmax, rho)
            if (rho > 1.01d0) q%ncoarse = q%ncoarse + 1
          enddo
        enddo
      enddo
      q%ratio = q%ratio/q%n105
    end subroutine cut_one

    ! facelets of block a declared chimera-cut whose ghost-1 x24 lies in block o
    subroutine masks(a, o, mk)
      integer, intent(in) :: a, o
      type(cut_face_mask_t), intent(out) :: mk(6)
      integer :: f, m, n
      do f = 1, blk(a)%nfaces
        if (.not. any(home(f, 1:blk(a)%face(f)%Nm, 1:blk(a)%face(f)%Nn, a) == o)) cycle
        allocate(mk(f)%m(blk(a)%face(f)%Nm, blk(a)%face(f)%Nn))
        do n = 1, blk(a)%face(f)%Nn
          do m = 1, blk(a)%face(f)%Nm
            mk(f)%m(m,n) = home(f, m, n, a) == o
          enddo
        enddo
      enddo
    end subroutine masks

    subroutine order_pairs()
      type(pair_t) :: tmp
      integer :: a, b2
      do a = 2, size(pairs)
        b2 = a
        do while (b2 > 1)
          if (.not. key_after([pairs(b2-1)%H, pairs(b2-1)%G], [pairs(b2)%H, pairs(b2)%G])) exit
          tmp = pairs(b2-1)
          pairs(b2-1) = pairs(b2)
          pairs(b2) = tmp
          b2 = b2 - 1
        enddo
      enddo
    end subroutine order_pairs

    ! every phase that holds a pair: no record 102 in any of its blocks
    subroutine check_one_coupling()
      integer :: ph, p, b2, f, m, n, pfirst
      do ph = 1, size(phase)
        pfirst = 0
        do p = 1, size(pairs)
          if (solves(blk(pairs(p)%H), phase(ph)%name)) then
            pfirst = p
            exit
          endif
        enddo
        if (pfirst == 0) cycle
        do b2 = 1, nb
          if (.not. solves(blk(b2), phase(ph)%name)) cycle
          do f = 1, blk(b2)%nfaces
            do n = 1, blk(b2)%face(f)%Nn
              do m = 1, blk(b2)%face(f)%Nm
                if (blk(b2)%face(f)%center(m,n)%bc%gp_id /= 102) cycle
                write(t,'(A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', b2, ' face ', f, &
                  ' would be written chimera (BC 102) in a phase whose blocks ', pairs(pfirst)%H, ' and ', &
                  pairs(pfirst)%G, ' are written cut-overlap (BC 105/106): a phase uses one overset coupling'
                call refuse(t)
              enddo
            enddo
          enddo
        enddo
      enddo
    end subroutine check_one_coupling

    ! a cell cut or retired in two pairs, a face of the cut file of two pairs, a cell inside two partners of its
    ! block, chained pairs sharing cells
    subroutine check_across_pairs()
      integer :: p1, p2, i, j, k, X, cnt, hits(2), ijk2(3), d
      integer, allocatable :: mark(:,:,:), fmark(:,:,:,:)
      character(len=16) :: role
      real(8) :: xm(3)
      logical :: found
      do X = 1, nb
        do p1 = 1, size(pairs)
          if (pairs(p1)%G /= X) cycle
          do p2 = p1 + 1, size(pairs)
            if (pairs(p2)%G /= X) cycle
            ! cut or retired in two pairs
            do k = 1, blk(X)%dim(3); do j = 1, blk(X)%dim(2); do i = 1, blk(X)%dim(1)
              if (pairs(p1)%res%cls(i,j,k) >= 1 .and. pairs(p2)%res%cls(i,j,k) >= 1) then
                three = [X, pairs(p1)%H, pairs(p2)%H]
                call sort3(three)
                xm = x24_of(blk(X), [i, j, k])
                write(t,'(A,I0,A,I0,A,I0,A,3(ES14.7,A))') '[ERROR] chimera-cut: blocks ', three(1), ', ', three(2), &
                  ', ', three(3), ' overlap at one point (', xm(1), ', ', xm(2), ', ', xm(3), &
                  '): three-block cut overlaps are not supported'
                call refuse(t)
              endif
            enddo; enddo; enddo
            ! a face listed by both
            allocate(fmark(3, 0:blk(X)%dim(1), 0:blk(X)%dim(2), 0:blk(X)%dim(3)))
            fmark = 0
            do e = 1, pairs(p1)%res%nface
              associate (key => pairs(p1)%res%fkey(:,e))
                fmark(key(1), key(2), key(3), key(4)) = 1
              end associate
            enddo
            do e = 1, pairs(p2)%res%nface
              associate (key => pairs(p2)%res%fkey(:,e))
                if (fmark(key(1), key(2), key(3), key(4)) == 0) cycle
                d = key(1)
                write(t,'(A,I0,A,I0,A,I0,A,I0,A,3(I0,A),I0,A)') '[ERROR] chimera-cut: block ', X, ' is cut by blocks ', &
                  pairs(p1)%H, ' and ', pairs(p2)%H, ': its face ', d, ' (', key(2), ', ', key(3), ', ', key(4), &
                  ') bounds cells of both cuts: two cut overlaps of one block must not share cells'
                call refuse(t)
              end associate
            enddo
            deallocate(fmark)
            call shared_cells(p1, p2, X)
          enddo
        enddo
        ! node mean inside two partners
        cnt = 0
        do p1 = 1, size(pairs)
          if (pairs(p1)%H == X .or. pairs(p1)%G == X) cnt = cnt + 1
        enddo
        if (cnt >= 2) then
          do k = 1, blk(X)%dim(3); do j = 1, blk(X)%dim(2); do i = 1, blk(X)%dim(1)
            xm = sum(cell_nodes(blk(X), i, j, k), dim=2)/8.d0
            cnt = 0
            do p1 = 1, size(pairs)
              if (pairs(p1)%H /= X .and. pairs(p1)%G /= X) cycle
              c = merge(pairs(p1)%G, pairs(p1)%H, pairs(p1)%H == X)
              call locate_point(blk(c), hin(c), xm, pair_snap(hmin(X), hmin(c), xmax(X), xmax(c)), ijk2, found)
              if (.not. found) cycle
              cnt = cnt + 1
              if (cnt <= 2) hits(cnt) = c
            enddo
            if (cnt >= 2) then
              three = [X, hits(1), hits(2)]
              call sort3(three)
              write(t,'(A,I0,A,I0,A,I0,A,3(ES14.7,A))') '[ERROR] chimera-cut: blocks ', three(1), ', ', three(2), &
                ', ', three(3), ' overlap at one point (', xm(1), ', ', xm(2), ', ', xm(3), &
                '): three-block cut overlaps are not supported'
              call refuse(t)
            endif
          enddo; enddo; enddo
        endif
        ! chained: X cut in p1, owner in p2
        do p1 = 1, size(pairs)
          if (pairs(p1)%G /= X) cycle
          do p2 = 1, size(pairs)
            if (pairs(p2)%H /= X) cycle
            allocate(mark(0:blk(X)%dim(1)+1, 0:blk(X)%dim(2)+1, 0:blk(X)%dim(3)+1))
            mark = 0
            call mark_owner_cells(pairs(p2), X, mark)
            do k = 1, blk(X)%dim(3); do j = 1, blk(X)%dim(2); do i = 1, blk(X)%dim(1)
              if (pairs(p1)%res%cls(i,j,k) < 1) cycle
              if (all(mark(i-1:i+1, j-1:j+1, k-1:k+1) == 0)) cycle
              if (mark(i,j,k) == 1) then
                role = 'a piece holder'
              elseif (mark(i,j,k) == 2) then
                role = 'a donor'
              else
                role = 'next to one'
              endif
              write(t,'(A,I0,A,I0,A,I0,A,3(I0,A),I0,A)') '[ERROR] chimera-cut: block ', X, ' is cut by block ', &
                pairs(p1)%H, ' and owns its overlap with block ', pairs(p2)%G, ': cell (', i, ', ', j, ', ', k, &
                ') of block ', X, ' is '//trim(merge('cut    ', 'retired', pairs(p1)%res%cls(i,j,k) == 1))// &
                ' in the first pair and '//trim(role)//' in the second: two cut overlaps of one block must not '// &
                'share cells'
              call refuse(t)
            enddo; enddo; enddo
            deallocate(mark)
          enddo
        enddo
      enddo
    end subroutine check_across_pairs

    ! The cut region of each pair (the cells of G it cuts, retires or merges) against the boundary records of G that
    ! the solvers refuse there at set-up. A pair that solves a gas phase (its file is MOSE's): a connection or periodic
    ! record (101, 201) on a cut or retired cell (the partner of a group, a whole cell, may carry one); on a 3-D mesh a
    ! record 200, whose two k faces the solver joins as a sector, on a cut, retired or merged cell; an inflow or outflow
    ! record (401-408, 410, 420) on a cut, retired or merged cell, a boundary that both blocks end on included. A pair of
    ! dispersed phases only (ICE's files): a 101 or 201 record on a retired cell, or on a cut cell whose face the cut
    ! file lists (covered in part); ICE takes an inlet or outlet there. Every record of a connection, periodic or 200
    ! type has its twin on the other side of its pair of faces, so the cell behind each facelet of G is the one tested.
    subroutine check_cut_region()
      integer :: p2, f, m, n, inner(3), cl, code, pp, nconn, naxis, nflow, tconn, tflow
      logical :: gas, grouped
      character(len=40) :: how
      do p2 = 1, size(pairs)
        associate (q => pairs(p2), r => pairs(p2)%res)
          gas = .false.
          do pp = 1, size(blk(q%G)%associated_phase)
            if (blk(q%G)%associated_phase(pp)%type == 'IG' .or. blk(q%G)%associated_phase(pp)%type == 'RF') &
              gas = .true.
          enddo
          do f = 1, blk(q%G)%nfaces
            nconn = 0
            naxis = 0
            nflow = 0
            tconn = 0
            tflow = 0
            do n = 1, blk(q%G)%face(f)%Nn
              do m = 1, blk(q%G)%face(f)%Nm
                call fmn2ijk(f, m, n, blk(q%G)%dim(1), blk(q%G)%dim(2), blk(q%G)%dim(3), inner(1), inner(2), inner(3))
                cl = r%cls(inner(1), inner(2), inner(3))
                grouped = r%grp(inner(1), inner(2), inner(3)) > 0
                if (cl == 0 .and. .not. grouped) cycle
                ! the code of the facelet in the gas file, as the writer prints it (gp_id, else ig_id); a connection,
                ! periodic or 200 code is gp_id, the same in the files of every phase
                code = blk(q%G)%face(f)%center(m,n)%bc%gp_id
                if (code == 0) code = blk(q%G)%face(f)%center(m,n)%bc%ig_id
                if (code == 101 .or. code == 201) then
                  if ((gas .and. cl >= 1) .or. cl == 2 .or. (cl == 1 .and. listed_face(r, f, inner))) then
                    nconn = nconn + 1
                    if (tconn == 0) tconn = code
                  endif
                elseif (code == 200 .and. gas .and. mesh_cfg%meshType == 3) then
                  naxis = naxis + 1
                elseif (gas .and. ((code >= 401 .and. code <= 408) .or. code == 410 .or. code == 420)) then
                  nflow = nflow + 1
                  if (tflow == 0) tflow = code
                endif
              enddo
            enddo
            if (nconn > 0) then
              if (gas) then
                how = ' cuts or retires'
              else
                how = ' retires, or cuts across this face'
              endif
              write(t,'(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,2A)') '[ERROR] chimera-cut: block ', q%G, ' face ', f, ': ', &
                nconn, ' facelets of the connection type ', tconn, ' lie on cells of block ', q%G, ' that block ', q%H, &
                trim(how), ': the cut region may not reach a connection or periodic face of the cut block'
              call refuse(t)
            endif
            if (naxis > 0) then
              write(t,'(A,I0,A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', q%G, ' face ', f, ': ', naxis, &
                ' facelets of type 200 lie on cells of block ', q%G, ' that block ', q%H, ' cuts, retires or merges: '// &
                'on a 3-D mesh the cut region may not reach the k faces joined as a sector (axisymmetric, 200)'
              call refuse(t)
            endif
            if (nflow > 0) then
              write(t,'(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', q%G, ' face ', f, ': ', &
                nflow, ' facelets of the inflow or outflow type ', tflow, ' lie on cells of block ', q%G, ' that block ', &
                q%H, ' cuts, retires or merges: an inlet or outlet may not lie on the cut region (a boundary that both '// &
                'blocks end on included)'
              call refuse(t)
            endif
          enddo
        end associate
      enddo
    end subroutine check_cut_region

    ! Two pairs cutting X (p1 before p2): no cell of X is cut, retired or a group member in both, nor a donor of one's
    ! 105 ghosts and cut, retired or a group member in the other (a retired cell is itself interpolated, a merged
    ! cell stands for its group); a donor of both is an active cell and is legal
    subroutine shared_cells(p1, p2, X)
      integer, intent(in) :: p1, p2, X
      integer, allocatable :: dm1(:,:,:), dm2(:,:,:)
      character(len=16) :: r1, r2
      integer :: i, j, k
      allocate(dm1(blk(X)%dim(1), blk(X)%dim(2), blk(X)%dim(3)), dm2(blk(X)%dim(1), blk(X)%dim(2), blk(X)%dim(3)))
      call mark_cut_donors(pairs(p1), X, dm1)
      call mark_cut_donors(pairs(p2), X, dm2)
      do k = 1, blk(X)%dim(3); do j = 1, blk(X)%dim(2); do i = 1, blk(X)%dim(1)
        r1 = cell_role(pairs(p1)%res, dm1, i, j, k)
        r2 = cell_role(pairs(p2)%res, dm2, i, j, k)
        if (r1 == '' .or. r2 == '' .or. (r1 == 'a donor' .and. r2 == 'a donor')) cycle
        write(t,'(A,I0,A,I0,A,I0,A,3(I0,A),I0,A)') '[ERROR] chimera-cut: block ', X, ' is cut by blocks ', &
          pairs(p1)%H, ' and ', pairs(p2)%H, ': cell (', i, ', ', j, ', ', k, ') of block ', X, ' is '//trim(r1)// &
          ' in the first pair and '//trim(r2)//' in the second: two cut overlaps of one block must not share cells'
        call refuse(t)
      enddo; enddo; enddo
      deallocate(dm1, dm2)
    end subroutine shared_cells

    ! cells of X (the cut block of q) that are donors of q's 105 ghosts
    subroutine mark_cut_donors(q, X, mark)
      type(pair_t), intent(in) :: q
      integer, intent(in) :: X
      integer, intent(out) :: mark(:,:,:)
      integer :: e2, l, v(3)
      mark = 0
      do e2 = 1, q%res%n105
        associate (fl => q%res%f105(e2))
          do l = 1, fl%n
            v = fl%d(:,l)
            if (any(v < 1) .or. any(v > blk(X)%dim)) cycle
            mark(v(1), v(2), v(3)) = 1
          enddo
        end associate
      enddo
    end subroutine mark_cut_donors

    ! what cell (i, j, k) of the cut block is to a pair: cut, retired, a group member (a partner), a 105 donor, or ''
    character(len=16) function cell_role(r, dm, i, j, k)
      type(cut_result_t), intent(in) :: r
      integer, intent(in) :: dm(:,:,:), i, j, k
      cell_role = ''
      if (r%cls(i,j,k) == 1) then
        cell_role = 'cut'
      elseif (r%cls(i,j,k) == 2) then
        cell_role = 'retired'
      elseif (r%grp(i,j,k) > 0) then
        cell_role = 'a partner'
      elseif (dm(i,j,k) > 0) then
        cell_role = 'a donor'
      endif
    end function cell_role

    ! cells of X (the owner of q) that q uses: 1 behind a 105 facelet, 2 a donor of a 106 ghost or a retired cell
    subroutine mark_owner_cells(q, X, mark)
      type(pair_t), intent(in) :: q
      integer, intent(in) :: X
      integer, intent(inout) :: mark(0:,0:,0:)
      integer :: e2, l, v(3)
      do e2 = 1, q%res%npc
        mark(q%res%ph(1,e2), q%res%ph(2,e2), q%res%ph(3,e2)) = 1
      enddo
      do e2 = 1, q%res%n106 + q%res%nret
        if (e2 <= q%res%n106) then
          associate (fl => q%res%f106(e2))
            do l = 1, fl%n
              v = fl%d(:,l)
              if (any(v < 1) .or. any(v > blk(X)%dim)) cycle
              if (mark(v(1), v(2), v(3)) == 0) mark(v(1), v(2), v(3)) = 2
            enddo
          end associate
        else
          associate (fl => q%res%ret(e2 - q%res%n106))
            do l = 1, fl%n
              v = fl%d(:,l)
              if (any(v < 1) .or. any(v > blk(X)%dim)) cycle
              if (mark(v(1), v(2), v(3)) == 0) mark(v(1), v(2), v(3)) = 2
            enddo
          end associate
        endif
      enddo
    end subroutine mark_owner_cells

    ! group ids 1..n over the mesh in increasing holder (deck block, k, j, i)
    subroutine number_groups()
      integer :: ntot, p2, g, a, b2, cur
      integer, allocatable :: key(:,:), ord(:)
      ntot = 0
      do p2 = 1, size(pairs)
        ntot = ntot + pairs(p2)%res%ngroup
        if (allocated(pairs(p2)%gid)) deallocate(pairs(p2)%gid)
        allocate(pairs(p2)%gid(pairs(p2)%res%ngroup))
      enddo
      allocate(key(6, ntot), ord(ntot))
      ntot = 0
      do p2 = 1, size(pairs)
        associate (r => pairs(p2)%res)
          do g = 1, r%ngroup
            ntot = ntot + 1
            key(1:4, ntot) = [pairs(p2)%G, r%hold(3:1:-1, r%gsmall(1,g), r%gsmall(2,g), r%gsmall(3,g))]
            key(5:6, ntot) = [p2, g]
            ord(ntot) = ntot
          enddo
        end associate
      enddo
      do a = 2, ntot
        cur = ord(a)
        b2 = a - 1
        do while (b2 >= 1)
          if (.not. key_after(key(1:4, ord(b2)), key(1:4, cur))) exit
          ord(b2+1) = ord(b2)
          b2 = b2 - 1
        enddo
        ord(b2+1) = cur
      enddo
      do a = 1, ntot
        pairs(key(5, ord(a)))%gid(key(6, ord(a))) = a
      enddo
    end subroutine number_groups

    ! record 105/106 of a facelet and the donors of one of its ghost cells (per-phase block numbers)
    subroutine store_fill(r, d, fl, id)
      integer, intent(in) :: r, d, id
      type(cut_fill_t), intent(in) :: fl
      integer :: l
      blk(r)%face(fl%face)%center(fl%fm, fl%fn)%bc%gp_id = id
      associate (cell => blk(r)%face(fl%face)%cell(fl%tgt(1), fl%tgt(2), fl%tgt(3)))
        if (allocated(cell%chimerainfo)) deallocate(cell%chimerainfo)
        allocate(cell%chimerainfo(fl%n, 5))
        do l = 1, fl%n
          cell%chimerainfo(l,1) = real(blk(d)%id, 8)
          cell%chimerainfo(l,2:4) = real(fl%d(:,l), 8)
          cell%chimerainfo(l,5) = fl%w(l)
        enddo
      end associate
    end subroutine store_fill

  end subroutine cut_overlap_wrapper

  ! ---------------------------------------------------------------------------------------------------- writer

  ! <prefix>cut.txt of the phase: written at level 1 when the phase holds a pair, else a file of that name removed.
  ! Every pair's lines are the same text in every phase file that holds it (the blocks of a pair solve the same phases).
  subroutine write_cut(name, blk, level)
    character(len=*), intent(in) :: name
    type(BC_block), intent(in) :: blk(:)
    integer, intent(in) :: level
    character(len=:), allocatable :: fname
    logical, allocatable :: inph(:)
    integer, allocatable :: cur(:)
    integer :: u, p, b, i, j, k, g, e, l, nc, nf, npc, nr, npair, cls, grp, best
    logical :: there
    real(8) :: v, rmax, smax
    if (level > 1) return
    if (trim(name) == '') then
      fname = outpath//'cut.txt'
    else
      fname = outpath//trim(name)//'-cut.txt'
    endif
    npair = 0
    if (allocated(pairs)) then
      allocate(inph(size(pairs)))
      do p = 1, size(pairs)
        inph(p) = solves(blk(pairs(p)%H), name)
      enddo
      npair = count(inph)
    endif
    if (npair == 0) then
      inquire(file=fname, exist=there)
      if (there) then
        open(newunit=u, file=fname, status='old')
        close(u, status='delete')
      endif
      return
    endif
    allocate(cur(size(pairs)))
    call execute_command_line('mkdir -p '//trim(outpath))
    open(newunit=u, file=fname, action='write', status='replace')
    write(u,'(A,I8)') 'CUT', 1
    ! the only comment line, of bounded length: the rule of the snap, the largest ru of the phase's pairs and its snap
    ! (the larger snap of two pairs of the same ru); every pair's snap and ru are in the log
    rmax = 0.d0
    smax = 0.d0
    do p = 1, size(pairs)
      if (.not. inph(p)) cycle
      if (pairs(p)%res%ru > rmax .or. (pairs(p)%res%ru == rmax .and. pairs(p)%res%snap > smax)) then
        rmax = pairs(p)%res%ru
        smax = pairs(p)%res%snap
      endif
    enddo
    write(u,'(5A)') '# ATLAS BCB cut-overlap, snap = max(1e-12 min(h_G, h_H), 64 eps max|X|) = ru 1e-12 min(h_G, h_H); '// &
      'largest ru ', es92(rmax), ' (snap ', es92(smax), ' m)'
    ! PAIRS by (H, G): the order of pairs
    write(u,'(A,I8)') 'PAIRS', npair
    do p = 1, size(pairs)
      if (.not. inph(p)) cycle
      write(u,'(2I8,ES24.16,I8)') blk(pairs(p)%H)%id, blk(pairs(p)%G)%id, pairs(p)%ratio, pairs(p)%ncoarse
    enddo
    ! CELLS: cut, retired and partner cells by (block, k, j, i)
    nc = 0
    do p = 1, size(pairs)
      if (inph(p)) nc = nc + count(pairs(p)%res%cls >= 1) + count(pairs(p)%res%cls == 0 .and. pairs(p)%res%grp > 0)
    enddo
    write(u,'(A,I8)') 'CELLS', nc
    do b = 1, size(blk)
      do k = 1, blk(b)%dim(3); do j = 1, blk(b)%dim(2); do i = 1, blk(b)%dim(1)
        do p = 1, size(pairs)
          if (.not. inph(p) .or. pairs(p)%G /= b) cycle
          associate (r => pairs(p)%res)
            cls = r%cls(i,j,k)
            g = r%grp(i,j,k)
            if (cls == 0 .and. g == 0) cycle
            grp = 0
            if (g > 0) grp = pairs(p)%gid(g)
            if (cls == 1) then
              v = r%vopen(i,j,k)
            elseif (cls == 2) then
              v = 0.d0
            else
              v = blk(b)%vol(i,j,k)
            endif
            write(u,'(6I8,4ES24.16)') blk(b)%id, i, j, k, cls, grp, v, r%xpos(:,i,j,k)
          end associate
        enddo
      enddo; enddo; enddo
    enddo
    ! FACES by (block, d, k, j, i): the pairs of one cut block merged
    nf = 0
    do p = 1, size(pairs)
      if (inph(p)) nf = nf + pairs(p)%res%nface
    enddo
    write(u,'(A,I8)') 'FACES', nf
    do b = 1, size(blk)
      cur = 1
      do
        best = 0
        do p = 1, size(pairs)
          if (.not. inph(p) .or. pairs(p)%G /= b) cycle
          if (cur(p) > pairs(p)%res%nface) cycle
          if (best == 0) then
            best = p
          elseif (key_after(face_key(best), face_key(p))) then
            best = p
          endif
        enddo
        if (best == 0) exit
        e = cur(best)
        write(u,'(5I8,6ES24.16)') blk(b)%id, pairs(best)%res%fkey(:,e), pairs(best)%res%fs(:,e), &
          pairs(best)%res%fx(:,e)
        cur(best) = e + 1
      enddo
    enddo
    ! PIECES in the order of H's 105 records, then (G block, k, j, i): the pairs of one owner merged
    npc = 0
    do p = 1, size(pairs)
      if (inph(p)) npc = npc + pairs(p)%res%npc
    enddo
    write(u,'(A,I8)') 'PIECES', npc
    do b = 1, size(blk)
      cur = 1
      do
        best = 0
        do p = 1, size(pairs)
          if (.not. inph(p) .or. pairs(p)%H /= b) cycle
          if (cur(p) > pairs(p)%res%npc) cycle
          if (best == 0) then
            best = p
          elseif (key_after(piece_key(best), piece_key(p))) then
            best = p
          endif
        enddo
        if (best == 0) exit
        e = cur(best)
        associate (r => pairs(best)%res)
          write(u,'(9I8,6ES24.16)') blk(b)%id, r%ph(:,e), blk(pairs(best)%G)%id, r%pg(:,e), r%ps(:,e), r%px(:,e)
        end associate
        cur(best) = e + 1
      enddo
    enddo
    ! RETIRED by (block, k, j, i): the pairs of one cut block merged
    nr = 0
    do p = 1, size(pairs)
      if (inph(p)) nr = nr + pairs(p)%res%nret
    enddo
    write(u,'(A,I8)') 'RETIRED', nr
    do b = 1, size(blk)
      cur = 1
      do
        best = 0
        do p = 1, size(pairs)
          if (.not. inph(p) .or. pairs(p)%G /= b) cycle
          if (cur(p) > pairs(p)%res%nret) cycle
          if (best == 0) then
            best = p
          elseif (kji_after(pairs(best)%res%ret(cur(best))%tgt, pairs(p)%res%ret(cur(p))%tgt)) then
            best = p
          endif
        enddo
        if (best == 0) exit
        associate (fl => pairs(best)%res%ret(cur(best)))
          write(u,'(5I8)') blk(b)%id, fl%tgt, fl%n
          do l = 1, fl%n
            write(u,'(4I8,ES24.16)') blk(pairs(best)%H)%id, fl%d(:,l), fl%w(l)
          enddo
        end associate
        cur(best) = cur(best) + 1
      enddo
    enddo
    close(u)

  contains

    function face_key(p2) result(kk)
      integer, intent(in) :: p2
      integer :: kk(4)
      associate (f => pairs(p2)%res%fkey(:, cur(p2)))
        kk = [f(1), f(4), f(3), f(2)]
      end associate
    end function face_key

    function piece_key(p2) result(kk)
      integer, intent(in) :: p2
      integer :: kk(7)
      associate (r => pairs(p2)%res, e2 => cur(p2))
        kk = [r%ph(4,e2), r%pf(2,e2), r%pf(1,e2), pairs(p2)%G, r%pg(3,e2), r%pg(2,e2), r%pg(1,e2)]
      end associate
    end function piece_key

  end subroutine write_cut

end module bc_cut_mod
