!> Checks of the cut overlap of two blocks (cut_overlap_mod): thirteen block pairs, each the owner H cutting the
!> block G (rotated, coarser and finer, warped, sheared against walls, axisymmetric wedges, faces on grid planes),
!> with the exact numbers of cut cells, retired cells, pieces and merged groups, the partners and the owner measure
!> of the reference implementation, the closure of every cut cell, the volume balance, the bounds of the open
!> volumes, the merging rules and the donor weights, one of them again 1e5 cells from the origin; the donor rule of
!> an owner on a target near an edge of its ghost layer; a box pair, also left-handed, whose every number and
!> position has a closed form; a box pair whose corner cells score two partners exactly alike; the trilinear inverse
!> among large coordinates; the owner of an overlap thinner than half a cell of one block, and the owner by node
!> means; a tapered block cut as right-handed; partners decided by their positions; a flat and an inverted cell, and
!> cells too small for their coordinates, refused; an input for every stop of the cut an input can reach.
program cut_geometry_check
  use grid_mod, only: block_type, mesh_cfg
  use intersection_mod, only: hexCentroid24, norm
  use cut_overlap_mod
  implicit none

  real(8), parameter :: PI = 4.d0*atan(1.d0)
  ! a cut cell is small (merged) below this open fraction
  real(8), parameter :: SMALL = 0.5d0 - 1.d-12

  ! smooth map of the unit cube onto a block
  type :: map_t
    integer :: kind = 1                 ! 1 box (rotated, warped), 2 sheared box, 3 axisymmetric wedge
    real(8) :: o(3) = 0.d0, L(3) = 1.d0, c(3) = 0.d0, R(3,3) = 0.d0
    logical :: warped = .false.
    real(8) :: amp = 0.d0
    real(8) :: xl = 0.d0, sh(2) = 0.d0
    real(8) :: x0 = 0.d0, lx = 1.d0, r0 = 0.d0, lr = 1.d0, dth = 0.d0, wr = 0.d0
  end type map_t

  integer :: nfail = 0
  ! the partners of the reference implementation (test/common/cut_geometry_partners.txt, the first argument)
  integer :: nref = 0
  character(len=8) :: refname(1000)
  integer :: refgrp(6,1000)
  ! the node plane i = taper_i of the next block built shrunk in y and z about taper_c by taper_f (none when < 0)
  integer :: taper_i = -1
  real(8) :: taper_f(2) = 1.d0, taper_c(2) = 0.5d0
  ! a node plane i = warp_i of the next block built moved to x = warp_x (none when warp_i < 0)
  integer :: warp_i = -1
  real(8) :: warp_x = 0.d0
  ! a translation of every node of the next blocks built
  real(8) :: shift(3) = 0.d0

  call read_partners()
  ! cut cells, retired cells, pieces, merged groups; on Aeq0.5, A0e0.5 and A0e1e-6 a layer of cut cells has the open
  ! fraction 0.5 in exact arithmetic, not small under the band; then the owner measure of G and of H (the mean cell
  ! size over the cells whose node mean lies inside the other block) of the reference implementation
  call geometry('A20_15f', 228, 57, 1084, 83, 8.333333d-2, 6.666667d-2)
  call geometry('A20_15c', 238, 59, 746, 98, 8.333333d-2, 1.041667d-1)
  call geometry('B', 186, 160, 471, 93, 8.411954d-2, 9.338984d-2)
  call geometry('C0.03', 238, 61, 1112, 85, 8.272032d-2, 6.666518d-2)
  call geometry('D', 30, 50, 60, 0, 4.997620d-2, 4.164683d-2)
  call geometry('Dw', 30, 40, 60, 10, 4.997620d-2, 4.164683d-2)
  call geometry('Ds', 30, 36, 66, 14, 4.997620d-2, 4.164683d-2)
  call geometry('Dws', 30, 36, 66, 14, 4.997620d-2, 4.164683d-2)
  call geometry('E', 248, 69, 1187, 109, 8.333333d-2, 6.666667d-2)
  call geometry('Aeq0', 192, 96, 440, 48, 8.333333d-2, 8.333333d-2)
  call geometry('Aeq0.5', 172, 80, 680, 45, 8.333333d-2, 8.333333d-2)
  call geometry('A0e0.5', 130, 45, 480, 80, 8.333333d-2, 1.000000d-1)
  call geometry('A0e1e-6', 130, 45, 480, 105, 8.333333d-2, 1.027040d-1)
  ! faces on grid planes 1e5 h from the origin: the round-off of the coordinates, 2e-12, is above 1e-12 h = 8e-14;
  ! the snap and every round-off threshold scale with it (ru = 1.4e3), the numbers are those of Aeq0
  call geometry('Aeq0', 192, 96, 440, 48, 8.333333d-2, 8.333333d-2, far=.true.)
  call cells_too_small()
  call owner_rule_near_an_edge()
  call box_pair(0)
  call box_pair(1)
  call box_pair(2)
  call tied_partners()
  call inverse_at_large_coordinates()
  call owner_of_a_thin_overlap()
  call owner_by_node_mean()
  call frame_of_a_tapered_block()
  call partners_by_position()
  call flat_and_inverted_cells()
  call stops_of_the_module()

  if (nfail > 0) then
    write(*,'(A,I0,A)') 'cut-geometry: ', nfail, ' check(s) FAILED'
    stop 1
  endif
  write(*,'(A)') 'cut-geometry: all checks passed'

contains

  subroutine check(ok, what)
    logical, intent(in) :: ok
    character(len=*), intent(in) :: what
    if (.not. ok) then
      nfail = nfail + 1
      write(*,'(A)') '  FAIL: '//what
    endif
  end subroutine check

  ! The merged groups of the reference implementation, from the file named by the first argument
  subroutine read_partners()
    character(len=600) :: path
    character(len=200) :: line
    integer :: u, ios
    call get_command_argument(1, path)
    open(newunit=u, file=trim(path), status='old', action='read', iostat=ios)
    call check(ios == 0, 'the partners of the reference implementation: cannot open "'//trim(path)//'"')
    if (ios /= 0) return
    do
      read(u,'(A)',iostat=ios) line
      if (ios /= 0) exit
      if (len_trim(line) == 0 .or. line(1:1) == '#') cycle
      nref = nref + 1
      read(line,*) refname(nref), refgrp(:,nref)
    enddo
    close(u)
    call check(nref == 735, 'the partners of the reference implementation: not 735 groups')
  end subroutine read_partners

  ! round half to even (the rounding of the maps' cell counts)
  integer function rnd(x)
    real(8), intent(in) :: x
    rnd = nint(x)
    if (abs(x - aint(x)) == 0.5d0) rnd = 2*nint(x/2.d0)
  end function rnd

  function rotation(ax, ay, az) result(R)
    real(8), intent(in) :: ax, ay, az
    real(8) :: R(3,3), Rx(3,3), Ry(3,3), Rz(3,3)
    Rx = reshape([1.d0, 0.d0, 0.d0, 0.d0, cos(ax), sin(ax), 0.d0, -sin(ax), cos(ax)], [3,3])
    Ry = reshape([cos(ay), 0.d0, -sin(ay), 0.d0, 1.d0, 0.d0, sin(ay), 0.d0, cos(ay)], [3,3])
    Rz = reshape([cos(az), sin(az), 0.d0, -sin(az), cos(az), 0.d0, 0.d0, 0.d0, 1.d0], [3,3])
    R = matmul(Rz, matmul(Ry, Rx))
  end function rotation

  function map_point(mp, s, t, u) result(x)
    type(map_t), intent(in) :: mp
    real(8), intent(in) :: s, t, u
    real(8) :: x(3), b(3), w(3), xl, r, th
    select case (mp%kind)
    case (1)
      b = [s*mp%L(1), t*mp%L(2), u*mp%L(3)]
      if (mp%warped) then
        w(1) = b(1) + mp%amp*mp%L(1)*sin(2.d0*PI*b(2)/mp%L(2))*sin(2.d0*PI*b(3)/mp%L(3))
        w(2) = b(2) + mp%amp*mp%L(2)*sin(2.d0*PI*b(3)/mp%L(3))*sin(2.d0*PI*b(1)/mp%L(1))
        w(3) = b(3) + mp%amp*mp%L(3)*sin(2.d0*PI*b(1)/mp%L(1))*sin(2.d0*PI*b(2)/mp%L(2))
        b = w
      endif
      b = (b + mp%o) - mp%c
      x(1) = mp%R(1,1)*b(1) + mp%R(1,2)*b(2) + mp%R(1,3)*b(3) + mp%c(1)
      x(2) = mp%R(2,1)*b(1) + mp%R(2,2)*b(2) + mp%R(2,3)*b(3) + mp%c(2)
      x(3) = mp%R(3,1)*b(1) + mp%R(3,2)*b(2) + mp%R(3,3)*b(3) + mp%c(3)
    case (2)
      x(2) = mp%o(2) + t*mp%L(2)
      x(3) = mp%o(3) + u*mp%L(3)
      xl = mp%xl + mp%sh(1)*(x(2) - mp%o(2)) + mp%sh(2)*(x(3) - mp%o(3))
      x(1) = xl + s*(mp%xl + mp%L(1) - xl)
    case default
      x(1) = mp%x0 + s*mp%lx
      r = mp%r0 + t*mp%lr + mp%wr*mp%lr*sin(PI*s)
      th = (u - 0.5d0)*mp%dth
      x(2) = r*cos(th)
      x(3) = r*sin(th)
    end select
  end function map_point

  ! A block of n cells from a map: interior nodes from the map, ghost nodes, volumes, bounds as the mesh reader's
  subroutine make_block(b, n, mp)
    type(block_type), intent(out) :: b
    integer, intent(in) :: n(3)
    type(map_t), intent(in) :: mp
    integer :: i, j, k, g(3)
    g = mesh_cfg%gc
    b%dim = n
    allocate(b%node(-g(1):n(1)+g(1), -g(2):n(2)+g(2), -g(3):n(3)+g(3)))
    do k = -g(3), n(3) + g(3); do j = -g(2), n(2) + g(2); do i = -g(1), n(1) + g(1)
      b%node(i,j,k)%c = 0.d0
    enddo; enddo; enddo
    do k = 0, n(3); do j = 0, n(2); do i = 0, n(1)
      b%node(i,j,k)%c(1:3) = map_point(mp, dble(i)/dble(n(1)), dble(j)/dble(n(2)), dble(k)/dble(n(3))) + shift
      if (i == taper_i) b%node(i,j,k)%c(2:3) = taper_c + taper_f*(b%node(i,j,k)%c(2:3) - taper_c)
      if (i == warp_i) b%node(i,j,k)%c(1) = warp_x
    enddo; enddo; enddo
    call b%build_geometry()
  end subroutine make_block

  function box_map(o, L, angles, centre, amp) result(mp)
    real(8), intent(in) :: o(3), L(3)
    real(8), intent(in), optional :: angles(3), centre(3), amp
    type(map_t) :: mp
    mp%kind = 1
    mp%o = o
    mp%L = L
    mp%c = o + L/2.d0
    if (present(centre)) mp%c = centre
    mp%R = rotation(0.d0, 0.d0, 0.d0)
    if (present(angles)) mp%R = rotation(angles(1)*(PI/180.d0), angles(2)*(PI/180.d0), angles(3)*(PI/180.d0))
    if (present(amp)) then
      mp%warped = .true.
      mp%amp = amp
    endif
  end function box_map

  function wedge_map(x0, lx, r0, lr, dth, wr) result(mp)
    real(8), intent(in) :: x0, lx, r0, lr, dth, wr
    type(map_t) :: mp
    mp%kind = 3
    mp%x0 = x0; mp%lx = lx; mp%r0 = r0; mp%lr = lr; mp%dth = dth; mp%wr = wr
  end function wedge_map

  ! The pair of a geometry: blk(1) = G, blk(2) = H, the 105 masks of H and the 106 masks of G
  subroutine build_pair(name, blk, m105, m106)
    character(len=*), intent(in) :: name
    type(block_type), intent(out) :: blk(2)
    type(cut_face_mask_t), intent(out) :: m105(6), m106(6)
    character(len=16) :: nm                    ! the name blank-padded: its first three characters always exist
    integer :: N, nH(3)
    real(8) :: h, hH, L(3), c(3), eps, sh, dth, wr, ax, ay
    logical :: chim105(6), chim106(6)
    type(map_t) :: mp
    N = 12
    h = 1.d0/N
    c = [0.5137d0, 0.4871d0, 0.5063d0]
    chim105 = .true.
    chim106 = .false.
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    nm = name
    if (nm(1:1) == 'D') then
      dth = 5.d0*(PI/180.d0)
      mesh_cfg%meshType = 2
      mesh_cfg%delthe = dth
      wr = 0.d0
      sh = 0.d0
      if (name == 'Dw' .or. name == 'Dws') wr = 0.08d0
      if (name == 'Ds' .or. name == 'Dws') sh = 0.0137d0
      call make_block(blk(1), [20, 10, 1], wedge_map(0.d0, 1.d0, 0.2d0, 0.5d0, dth, 0.d0))
      call make_block(blk(2), [rnd(12.5d0), rnd(6.25d0), 1], wedge_map(0.3d0 + sh, 0.5d0, 0.35d0 + sh, 0.25d0, dth, wr))
      chim105 = [.true., .true., .true., .true., .false., .false.]
    elseif (name == 'B') then
      call make_block(blk(1), [rnd(0.6d0*N), N, N], box_map([0.d0, 0.d0, 0.d0], [0.6d0, 1.d0, 1.d0]))
      nH = [rnd(0.7d0*N*0.8d0), rnd(N*0.8d0), rnd(N*0.8d0)]
      mp%kind = 2
      mp%xl = 0.3d0
      mp%L = [0.7d0, 1.d0, 1.d0]
      mp%o = 0.d0
      mp%sh = [0.2d0, 0.1d0]
      call make_block(blk(2), nH, mp)
      chim105 = [.true., .false., .false., .false., .false., .false.]
      chim106 = [.false., .true., .false., .false., .false., .false.]
    else
      call make_block(blk(1), [N, N, N], box_map([0.d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0]))
      if (nm(1:3) == 'A0e') then
        read(nm(4:), *) eps
        nH = [max(2, rnd(0.5d0/(1.25d0*h))), max(2, rnd(0.4d0/(1.25d0*h))), max(2, rnd(0.4d0/(1.25d0*h)))]
        call make_block(blk(2), nH, box_map([0.25d0 + eps*h, 0.3d0 + 0.5d0*h, 0.3d0 + 0.5d0*h], &
          [0.5d0 + (0.5d0 - eps)*h, 0.4d0, 0.4d0]))
      elseif (nm(1:3) == 'Aeq') then
        read(nm(4:), *) sh
        nH = [N/2, max(2, rnd(0.4d0*N)), max(2, rnd(0.4d0*N))]
        call make_block(blk(2), nH, box_map([0.25d0 + sh*h, 0.3d0 + sh*h, 0.3d0 + sh*h], &
          [nH(1)*h, nH(2)*h, nH(3)*h]))
      elseif (name == 'E') then
        hH = 0.8d0*h
        nH = rnd(0.45d0/hH)
        L = nH*hH
        call make_block(blk(2), nH, box_map(c - L/2.d0, L, [5.d0, 3.d0, 40.d0], c))
      else
        ! A<ax>_<ay><c|f>, C<amp>: owner coarser (h_H = 1.25 h) or finer (0.8 h)
        ax = 20.d0
        ay = 15.d0
        hH = 0.8d0*h
        if (name == 'A20_15c') hH = 1.25d0*h
        L = [0.5d0, 0.4d0, 0.4d0]
        nH(1) = max(2, rnd(L(1)/hH)); nH(2) = max(2, rnd(L(2)/hH)); nH(3) = max(2, rnd(L(3)/hH))
        L = nH*hH
        if (nm(1:1) == 'C') then
          read(nm(2:), *) eps
          mesh_cfg%meshType = 3
          call make_block(blk(1), [N, N, N], box_map([0.d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0], amp=eps))
          call make_block(blk(2), nH, box_map(c - L/2.d0, L, [ax, ay, 10.d0], c, amp=eps))
        else
          call make_block(blk(2), nH, box_map(c - L/2.d0, L, [ax, ay, 10.d0], c))
        endif
      endif
    endif
    call masks(blk(2)%dim, chim105, m105)
    call masks(blk(1)%dim, chim106, m106)
  end subroutine build_pair

  subroutine masks(n, on, m)
    integer, intent(in) :: n(3)
    logical, intent(in) :: on(6)
    type(cut_face_mask_t), intent(out) :: m(6)
    integer :: f, mm(6), nn(6)
    mm = [n(2), n(2), n(1), n(1), n(1), n(1)]
    nn = [n(3), n(3), n(3), n(3), n(2), n(2)]
    do f = 1, 6
      if (.not. on(f)) cycle
      allocate(m(f)%m(mm(f), nn(f)))
      m(f)%m = .true.
    enddo
  end subroutine masks

  real(8) function min_size(b)
    type(block_type), intent(in) :: b
    integer :: i, j, k
    min_size = huge(1.d0)
    do k = 1, b%dim(3); do j = 1, b%dim(2); do i = 1, b%dim(1)
      min_size = min(min_size, cell_size(b, i, j, k))
    enddo; enddo; enddo
  end function min_size

  function x24(b, ijk) result(x)
    type(block_type), intent(in) :: b
    integer, intent(in) :: ijk(3)
    real(8) :: x(3), v
    call hexCentroid24(cell_nodes(b, ijk(1), ijk(2), ijk(3)), v, x)
  end function x24

  ! ------------------------------------------------------------------------------------------------ the geometries

  ! far: every node translated by 1e5 h_G along (1, 1, 1); the tolerances of the checks of round-off times ru
  subroutine geometry(name, n1, n2, npc, ngr, hbG, hbH, far)
    character(len=*), intent(in) :: name
    integer, intent(in) :: n1, n2, npc, ngr
    real(8), intent(in) :: hbG, hbH
    logical, intent(in), optional :: far
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    real(8) :: snap, hG, hH, hc, mG, mH, xG, xH, ru
    integer :: npieces, p, g, i, j, k, nbad, t, nref1
    integer :: s(3), q(3)
    character(len=200) :: tag
    tag = trim(name)//': '
    if (present(far)) then
      shift = 1.d5*hbG
      tag = trim(name)//' far: '
    endif
    call build_pair(name, blk, m105, m106)
    shift = 0.d0
    call block_scales(blk(1), hG, xG)
    call block_scales(blk(2), hH, xH)
    snap = pair_snap(hG, hH, xG, xH)
    call cut_pair(blk, 2, 1, m105, m106, snap, res)
    call check(res%ierr == 0, trim(tag)//'cut_pair stopped: '//trim(res%msg))
    if (res%ierr /= 0) return
    ru = res%ru
    npieces = 0
    do p = 1, res%npc
      if (norm(res%ps(:,p)) > 1.d-10*hH**2) npieces = npieces + 1
    enddo
    write(*,'(A,A14,4(A,I0),A,ES9.2,A,ES9.2,A,ES9.2,A,2ES10.2,A,ES9.2)') '  ', tag(1:len_trim(tag)-1), ' class1 ', &
      count(res%cls == 1), ' class2 ', count(res%cls == 2), ' pieces ', npieces, ' groups ', res%ngroup, &
      '  closure ', res%closure, ' piecesum ', res%pdefect, ' balance ', abs(res%vcut - res%vdiv)/res%vdiv, &
      ' o ', res%omin, res%omax - 1.d0, ' ru ', ru
    call check(count(res%cls == 1) == n1, trim(tag)//'number of cut cells')
    call check(count(res%cls == 2) == n2, trim(tag)//'number of retired cells')
    call check(npieces == npc, trim(tag)//'number of pieces')
    call check(res%npc == npc, trim(tag)//'a piece below 1e-10 h_H^2')
    call check(res%ngroup == ngr, trim(tag)//'number of merged groups')
    call check(res%closure <= ru*1.4d-12, trim(tag)//'closure of a cut cell')
    call check(res%pdefect <= ru*1.d-12, trim(tag)//'pieces of a facelet do not sum to the facelet')
    call check(abs(res%vcut - res%vdiv) <= ru*5.d-14*res%vdiv, trim(tag)//'volume removed against the overlap volume')
    call check(res%omin >= -ru*1.d-13 .and. res%omax <= 1.d0 + ru*1.4d-13, trim(tag)//'raw open fraction out of bounds')
    ! merging: every small cut cell in one pair with a face neighbour of open fraction 0.5 or more
    nbad = 0
    do k = 1, res%nG(3); do j = 1, res%nG(2); do i = 1, res%nG(1)
      if (res%cls(i,j,k) == 1 .and. res%vopen(i,j,k)/blk(1)%vol(i,j,k) < SMALL .and. res%grp(i,j,k) == 0) &
        nbad = nbad + 1
    enddo; enddo; enddo
    call check(nbad == 0, trim(tag)//'a small cut cell (open fraction below 0.5 - 1e-12) not merged')
    nbad = 0
    do g = 1, res%ngroup
      s = res%gsmall(:,g)
      q = res%gpart(:,g)
      if (sum(abs(q - s)) /= 1 .or. any(q < 1) .or. any(q > res%nG)) nbad = nbad + 1
      if (.not. (res%cls(s(1),s(2),s(3)) == 1 .and. res%vopen(s(1),s(2),s(3))/blk(1)%vol(s(1),s(2),s(3)) < SMALL)) &
        nbad = nbad + 1
      if (.not. (res%cls(q(1),q(2),q(3)) == 0 .or. (res%cls(q(1),q(2),q(3)) == 1 .and. &
        res%vopen(q(1),q(2),q(3))/blk(1)%vol(q(1),q(2),q(3)) >= SMALL))) nbad = nbad + 1
      if (count(res%grp == g) /= 2 .or. res%grp(s(1),s(2),s(3)) /= g .or. res%grp(q(1),q(2),q(3)) /= g) &
        nbad = nbad + 1
      if (.not. all(res%hold(:,s(1),s(2),s(3)) == lower(s, q)) .or. .not. all(res%hold(:,q(1),q(2),q(3)) == lower(s, q))) &
        nbad = nbad + 1
      if (g > 1) then
        if (.not. later(lower(s, q), lower(res%gsmall(:,g-1), res%gpart(:,g-1)))) nbad = nbad + 1
      endif
    enddo
    call check(nbad == 0, trim(tag)//'a merged group breaks the merging rules')
    ! the partner of every small cell the reference implementation merges with a margin above 1e-6
    nbad = 0
    nref1 = 0
    do t = 1, nref
      if (refname(t) /= name) cycle
      nref1 = nref1 + 1
      do g = 1, res%ngroup
        if (all(res%gsmall(:,g) == refgrp(1:3,t))) exit
      enddo
      if (g > res%ngroup) then
        nbad = nbad + 1
      elseif (.not. all(res%gpart(:,g) == refgrp(4:6,t))) then
        nbad = nbad + 1
      endif
    enddo
    write(*,'(A,A10,A,I0,A,I0)') '  ', name, ' partners compared with the reference ', nref1, ', different ', nbad
    call check(nbad == 0, trim(tag)//'a partner differs from the reference implementation''s')
    ! donors
    hc = min(hG, hH)
    call donors(res%ret, res%nret, blk(2), 'retired', .true., hc, snap, tag)
    call donors(res%f106, res%n106, blk(2), '106', .true., hc, snap, tag)
    call donors(res%f105, res%n105, blk(1), '105', .false., hc, snap, tag)
    ! non-vacuity
    call check(res%npc > 0 .and. count(res%cls == 1) > 0, trim(tag)//'no piece or no cut cell')
    ! owner measure, to the seven digits of the reference values
    ! (C0.03: the reference decides membership on trilinear cells, locate_point on the 24-tetrahedron cells, and two
    ! node means of G near H's warped boundary fall apart, 151 members against 153: G's measure is compared at the
    ! bound two members out of 151 give when the sizes lie within 0.8 % of their mean, 1e-4)
    call owner_measure(blk, 1, 2, snap, mG, mH)
    write(*,'(A,A10,A,2ES15.7,A,2ES15.7)') '  ', name, ' owner measure of G, H', mG, mH, '; reference', hbG, hbH
    call check(abs(mG - hbG) <= merge(1.d-4, 1.d-6, name == 'C0.03')*hbG .and. abs(mH - hbH) <= 1.d-6*hbH, &
      trim(tag)//'owner measure of G or H')
  end subroutine geometry

  function lower(a, b) result(c)
    integer, intent(in) :: a(3), b(3)
    integer :: c(3)
    if (later(a, b)) then
      c = b
    else
      c = a
    endif
  end function lower

  logical function later(a, b)
    integer, intent(in) :: a(3), b(3)
    if (a(3) /= b(3)) then
      later = a(3) > b(3)
    elseif (a(2) /= b(2)) then
      later = a(2) > b(2)
    else
      later = a(1) > b(1)
    endif
  end function later

  ! Donor sets: positive weights summing to 1; where nothing was dropped or merged, the weights reproduce the target
  ! (trilinear on the 24-tetrahedron centroids; to 1e-13 h + (snap - 1e-12 h), h the smaller cell size of the pair:
  ! 1e-13 h when the snap is 1e-12 h); an owner's set (retired, 106) drops exactly the edge and corner ghosts,
  ! renormalising the others, and keeps none
  subroutine donors(fl, n, b, what, owner, h, snap, tag)
    type(cut_fill_t), intent(in) :: fl(:)
    integer, intent(in) :: n
    type(block_type), intent(in) :: b
    character(len=*), intent(in) :: what, tag
    logical, intent(in) :: owner
    real(8), intent(in) :: h, snap
    integer :: t, m, q, nw, nx, na, nk, nd
    real(8) :: x(3), dsum, wmax, xmax
    logical :: drop
    nw = 0; nx = 0; na = 0; nk = 0; nd = 0
    wmax = 0.d0; xmax = 0.d0
    do t = 1, n
      associate (f => fl(t))
        if (f%n < 1 .or. any(f%w(1:f%n) <= 0.d0)) nw = nw + 1
        wmax = max(wmax, abs(sum(f%w(1:f%n)) - 1.d0))
        if (f%ndrop == 0 .and. f%n == f%nraw) then
          if (all(f%d(:,1:f%n) == f%draw(:,1:f%n))) then
            x = 0.d0
            do m = 1, f%n
              x = x + f%w(m)*x24(b, f%d(:,m))
            enddo
            xmax = max(xmax, norm(x - f%x)/h)
          endif
        endif
        if (owner) then
          dsum = 0.d0
          nd = 0
          do m = 1, f%nraw
            q = count(f%draw(:,m) < 1 .or. f%draw(:,m) > b%dim)
            drop = q > 1 .or. (q == 1 .and. .not. any(f%draw(:,m) == 0 .or. f%draw(:,m) == b%dim + 1))
            if (drop) then
              nd = nd + 1
              dsum = dsum + f%wraw(m)
              if (q < 2) na = na + 1
            endif
          enddo
          if (nd /= f%ndrop .or. f%n /= f%nraw - nd) na = na + 1
          do m = 1, f%n
            if (count(f%d(:,m) < 1 .or. f%d(:,m) > b%dim) > 1) nk = nk + 1
            do q = 1, f%nraw
              if (all(f%draw(:,q) == f%d(:,m))) exit
            enddo
            if (q > f%nraw) then
              na = na + 1
            elseif (abs(f%w(m) - f%wraw(q)/(1.d0 - dsum)) > 1.d-14) then
              na = na + 1
            endif
          enddo
        endif
      end associate
    enddo
    call check(nw == 0, trim(tag)//what//' donors: a set empty or a weight not positive')
    call check(wmax <= 1.d-12, trim(tag)//what//' donors: weights do not sum to 1')
    write(*,'(A,A,A,ES9.2,A,ES9.2)') '  ', trim(tag)//what, ' donors: sum of weights - 1 up to', wmax, &
      ', target reproduced to', xmax
    call check(xmax <= 1.d-13 + (snap - 1.d-12*h)/h, trim(tag)//what//' donors: weights do not reproduce the target')
    call check(na == 0, trim(tag)//what//' donors: a dropped vertex is not an edge or corner ghost, or a kept weight '// &
      'is not its raw weight renormalised')
    call check(nk == 0, trim(tag)//what//' donors: an edge or corner ghost kept')
  end subroutine donors

  ! ------------------------------------------------------------------------------------- the owner rule near an edge

  ! Uniform owner of unit cells; a target 0.25 from its i- and j- faces, on a centre plane of k: the raw trilinear
  ! weights take an interior cell, two face ghosts and an edge ghost; the owner's rule drops the edge ghost
  subroutine owner_rule_near_an_edge()
    type(block_type) :: b
    integer :: n, d(3,8), ndrop, ierr, m
    real(8) :: w(8), want
    logical :: ok
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    call make_block(b, [4, 4, 4], box_map([0.d0, 0.d0, 0.d0], [4.d0, 4.d0, 4.d0]))
    call donor_weights(b, [0.25d0, 0.25d0, 2.5d0], DONOR_PLAIN, [1, 1, 3], n, d, w, ndrop, ierr)
    ok = ierr == 0 .and. n == 4 .and. ndrop == 0
    do m = 1, n
      if (all(d(:,m) == [0, 0, 3])) ok = ok .and. abs(w(m) - 0.0625d0) <= 1.d-15
      if (all(d(:,m) == [1, 1, 3])) ok = ok .and. abs(w(m) - 0.5625d0) <= 1.d-15
    enddo
    call check(ok, 'owner near an edge: raw weights 0.5625, 0.1875, 0.1875, 0.0625 expected')
    call donor_weights(b, [0.25d0, 0.25d0, 2.5d0], DONOR_OWNER, [1, 1, 3], n, d, w, ndrop, ierr)
    ok = ierr == 0 .and. n == 3 .and. ndrop == 1
    do m = 1, n
      want = 0.2d0
      if (all(d(:,m) == [1, 1, 3])) want = 0.6d0
      if (all(d(:,m) == [0, 0, 3])) want = -1.d0
      ok = ok .and. abs(w(m) - want) <= 1.d-15
    enddo
    write(*,'(A,I0,A,I0,A,8F8.4)') '  owner near an edge: ', n, ' donors, ', ndrop, ' dropped, weights', w(1:n)
    call check(ok, 'owner near an edge: the edge ghost is not dropped (0.6, 0.2, 0.2 expected)')
  end subroutine owner_rule_near_an_edge

  ! -------------------------------------------------------------------------------------------------- the box pair

  ! G = [0, 2]^3 of 8^3 cells; H = 5^3 cells of 0.1875 on x [0.5625, 1.5] (its x-max face on a grid plane of G),
  ! y [0.59375, 1.53125], z [0.53125, 1.46875], every face cut: the numbers of the closed form. mirror 1: G's nodes
  ! numbered from z = 2 down (a left-handed G), 2: H's likewise; the numbers are the same, the partner offsets along
  ! k of a left-handed G swapped (9 and 9)
  subroutine box_pair(mirror)
    integer, intent(in) :: mirror
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    real(8) :: snap, sopen, scut, V
    integer :: hist(8), nret4, nret8, t, g, i, j, k, off(3), noff(4), nclosed, npart
    real(8) :: wmin
    character(len=40) :: tag
    tag = 'box pair'
    if (mirror == 1) tag = 'box pair, left-handed G'
    if (mirror == 2) tag = 'box pair, left-handed H'
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    if (mirror == 1) then
      call make_block(blk(1), [8, 8, 8], box_map([0.d0, 0.d0, 2.d0], [2.d0, 2.d0, -2.d0]))
    else
      call make_block(blk(1), [8, 8, 8], box_map([0.d0, 0.d0, 0.d0], [2.d0, 2.d0, 2.d0]))
    endif
    if (mirror == 2) then
      call make_block(blk(2), [5, 5, 5], box_map([0.5625d0, 0.59375d0, 1.46875d0], [0.9375d0, 0.9375d0, -0.9375d0]))
    else
      call make_block(blk(2), [5, 5, 5], box_map([0.5625d0, 0.59375d0, 0.53125d0], [0.9375d0, 0.9375d0, 0.9375d0]))
    endif
    call masks(blk(2)%dim, [.true., .true., .true., .true., .true., .true.], m105)
    call masks(blk(1)%dim, [.false., .false., .false., .false., .false., .false.], m106)
    snap = 1.d-12*min(min_size(blk(1)), min_size(blk(2)))
    call cut_pair(blk, 2, 1, m105, m106, snap, res)
    call check(res%ierr == 0, trim(tag)//': cut_pair stopped: '//trim(res%msg))
    if (res%ierr /= 0) return
    V = 0.25d0**3
    sopen = 0.d0
    scut = 0.d0
    npart = 0
    do k = 1, 8; do j = 1, 8; do i = 1, 8
      if (res%cls(i,j,k) == 1) sopen = sopen + res%vopen(i,j,k)
      if (res%cls(i,j,k) >= 1) scut = scut + (blk(1)%vol(i,j,k) - res%vopen(i,j,k))
    enddo; enddo; enddo
    nclosed = 0
    do t = 1, res%nface
      if (all(res%fs(:,t) == 0.d0)) nclosed = nclosed + 1
    enddo
    noff = 0
    do g = 1, res%ngroup
      off = res%gpart(:,g) - res%gsmall(:,g)
      if (all(off == [0, 0, -1])) noff(1) = noff(1) + 1
      if (all(off == [0, 0, 1])) noff(2) = noff(2) + 1
      if (all(off == [-1, 0, 0])) noff(3) = noff(3) + 1
      if (all(off == [0, -1, 0])) noff(4) = noff(4) + 1
      if (res%cls(res%gpart(1,g), res%gpart(2,g), res%gpart(3,g)) == 0) npart = npart + 1
    enddo
    hist = 0
    wmin = huge(1.d0)
    do t = 1, res%n105
      hist(res%f105(t)%n) = hist(res%f105(t)%n) + 1
      wmin = min(wmin, minval(res%f105(t)%w(1:res%f105(t)%n)))
    enddo
    nret4 = 0
    nret8 = 0
    do t = 1, res%nret
      if (res%ret(t)%n == 4) nret4 = nret4 + 1
      if (res%ret(t)%n == 8) nret8 = nret8 + 1
    enddo
    write(*,'(A,6(I0,A),2(ES23.16,A))') '  '//trim(tag)//': class1 ', count(res%cls == 1), ' class2 ', count(res%cls == 2), &
      ' groups ', res%ngroup, ' faces ', res%nface, ' (closed ', nclosed, ') pieces ', res%npc, &
      ' sum V_open ', sopen, ' sum V - V_open ', scut, ''
    write(*,'(A,8I4,A,ES12.5)') '  '//trim(tag)//': donors per 105 ghost (1..8)', hist, ', min weight', wmin
    call check(count(res%cls == 1) == 82 .and. count(res%cls == 2) == 18, trim(tag)//': classes (82 cut, 18 retired)')
    call check(res%ngroup == 42 .and. npart == 42, trim(tag)//': 42 groups, every partner untouched')
    call check(all(noff == [9, 9, 12, 12]), trim(tag)//': partner offsets (0,0,-1) 9, (0,0,1) 9, (-1,0,0) 12, (0,-1,0) 12')
    call check(res%nface == 171 .and. nclosed == 42, trim(tag)//': 171 faces, 42 closed')
    call check(res%npc == 382, trim(tag)//': 382 pieces')
    call check(res%nret == 18 .and. nret4 == 6 .and. nret8 == 12, trim(tag)//': retired donors 4 (6 cells) or 8 (12)')
    call check(res%n105 == 300 .and. all(hist == [2, 32, 18, 97, 0, 41, 16, 94]), trim(tag)//': donors per 105 ghost')
    call check(abs(wmin - 0.0078125d0) <= 1.d-15, trim(tag)//': smallest 105 weight 1/128')
    call check(abs(sopen - 0.738525390625d0) <= 2.3d-13*V*82, trim(tag)//': sum of the open volumes of the cut cells')
    call check(abs(scut - 0.823974609375d0) <= 2.3d-13*V*100, trim(tag)//': volume of G inside H')
    call box_positions(blk, res, merge([1.d0, 1.d0, -1.d0], [1.d0, 1.d0, 1.d0], mirror == 1), &
      merge([1.d0, 1.d0, -1.d0], [1.d0, 1.d0, 1.d0], mirror == 2), tag)
  end subroutine box_pair

  ! ------------------------------------------------------------------------------------ positions of the box pair

  ! Bounds of the nodes of cell (i, j, k) of b
  subroutine node_box(b, i, j, k, lo, hi)
    type(block_type), intent(in) :: b
    integer, intent(in) :: i, j, k
    real(8), intent(out) :: lo(3), hi(3)
    integer :: a, bb, c
    lo = huge(1.d0)
    hi = -huge(1.d0)
    do c = k - 1, k; do bb = j - 1, j; do a = i - 1, i
      lo = min(lo, b%node(a,bb,c)%c(1:3))
      hi = max(hi, b%node(a,bb,c)%c(1:3))
    enddo; enddo; enddo
  end subroutine node_box

  ! The box pair's positions against their closed forms (boxes of G and H: axis-aligned, dyadic): the position of every
  ! cell (its centre, or for a cut cell the centroid of the box minus H), the open vector and centroid of every listed
  ! face (the face rectangle minus H's section, closed faces 0 and the centre), the vector and centroid of every piece
  ! (the facelet of H within the cell of G) and the piece sum of every cell; the open volume of every cut cell. sG, sH:
  ! the sign of each axis along increasing index (-1 on a mirrored axis). Tolerances of the known-answer pair (measured
  ! x 100): positions 1.2e-11 h, volumes 2.3e-13 V, face vectors 2.2e-13 h_G^2, piece vectors and sums 4e-13 h_H^2
  subroutine box_positions(blk, res, sG, sH, tag)
    type(block_type), intent(in) :: blk(2)
    type(cut_result_t), intent(in) :: res
    real(8), intent(in) :: sG(3), sH(3)
    character(len=*), intent(in) :: tag
    real(8) :: hlo(3), hhi(3), clo(3), chi(3), olo(3), ohi(3), V, vo, xe(3), hG, hH, h
    real(8) :: dpos, dvo, dfv, dfx, dpv, dpx, dps, X, rlo(3), rhi(3), ae, ac, ce(3), cc(3), fe(3), nrm(3)
    real(8), allocatable :: pe(:,:,:,:)
    integer :: i, j, k, t, d, a1, a2, lo(3), up(3), q, fH, hc(3), gc(3), nbadc
    logical :: closed
    integer, allocatable :: np(:,:,:)
    hG = 0.25d0
    hH = 0.1875d0
    h = hH
    ! H's box
    hlo = huge(1.d0)
    hhi = -huge(1.d0)
    do k = 1, res%nH(3); do j = 1, res%nH(2); do i = 1, res%nH(1)
      call node_box(blk(2), i, j, k, clo, chi)
      hlo = min(hlo, clo)
      hhi = max(hhi, chi)
    enddo; enddo; enddo
    ! cells
    dpos = 0.d0
    dvo = 0.d0
    nbadc = 0
    do k = 1, res%nG(3); do j = 1, res%nG(2); do i = 1, res%nG(1)
      call node_box(blk(1), i, j, k, clo, chi)
      V = product(chi - clo)
      olo = max(clo, hlo)
      ohi = min(chi, hhi)
      vo = 0.d0
      if (all(ohi > olo)) vo = product(ohi - olo)
      xe = 0.5d0*(clo + chi)
      if (res%cls(i,j,k) == 1 .and. (V - vo)/V > 1.d-10) xe = (V*xe - vo*0.5d0*(olo + ohi))/(V - vo)
      if (vo >= V .neqv. res%cls(i,j,k) == 2) nbadc = nbadc + 1
      if (res%cls(i,j,k) == 1) dvo = max(dvo, abs(res%vopen(i,j,k) - (V - vo))/V)
      dpos = max(dpos, norm(res%xpos(:,i,j,k) - xe)/hG)
    enddo; enddo; enddo
    ! listed faces
    dfv = 0.d0
    dfx = 0.d0
    do t = 1, res%nface
      d = res%fkey(1,t)
      lo = res%fkey(2:4,t)
      up = lo
      up(d) = lo(d) + 1
      ! closed: a retired cell on either side, or H's section covers the whole face
      closed = .false.
      if (lo(d) >= 1) closed = res%cls(lo(1),lo(2),lo(3)) == 2
      if (up(d) <= res%nG(d)) closed = closed .or. res%cls(up(1),up(2),up(3)) == 2
      a1 = merge(2, 1, d == 1)
      a2 = merge(2, 3, d == 3)
      ! the face's rectangle from the cell on its upper side (lo(d) + 1), or the lower one on the block's last plane
      if (lo(d) < res%nG(d)) then
        lo(d) = lo(d) + 1
        call node_box(blk(1), lo(1), lo(2), lo(3), rlo, rhi)
        X = merge(rlo(d), rhi(d), sG(d) > 0.d0)
      else
        call node_box(blk(1), lo(1), lo(2), lo(3), rlo, rhi)
        X = merge(rhi(d), rlo(d), sG(d) > 0.d0)
      endif
      ae = (rhi(a1) - rlo(a1))*(rhi(a2) - rlo(a2))
      ce = 0.5d0*(rlo + rhi)
      ce(d) = X
      ac = 0.d0
      cc = 0.d0
      if (X >= hlo(d) .and. X <= hhi(d)) then
        olo = max(rlo, hlo)
        ohi = min(rhi, hhi)
        if (ohi(a1) > olo(a1) .and. ohi(a2) > olo(a2)) then
          ac = (ohi(a1) - olo(a1))*(ohi(a2) - olo(a2))
          cc = 0.5d0*(olo + ohi)
          cc(d) = X
        endif
      endif
      fe = 0.d0
      xe = ce
      if (.not. closed .and. ae - ac > 1.d-13*ae) then
        fe(d) = sG(d)*(ae - ac)
        xe = (ae*ce - ac*cc)/(ae - ac)
      endif
      dfv = max(dfv, norm(res%fs(:,t) - fe)/hG**2)
      dfx = max(dfx, norm(res%fx(:,t) - xe)/hG)
    enddo
    ! pieces, and their sum per cell
    allocate(pe(3,res%nG(1),res%nG(2),res%nG(3)), np(res%nG(1),res%nG(2),res%nG(3)))
    pe = 0.d0
    np = 0
    dpv = 0.d0
    dpx = 0.d0
    do q = 1, res%npc
      hc = res%ph(1:3,q)
      fH = res%ph(4,q)
      gc = res%pg(:,q)
      d = (fH + 1)/2
      a1 = merge(2, 1, d == 1)
      a2 = merge(2, 3, d == 3)
      call node_box(blk(2), hc(1), hc(2), hc(3), rlo, rhi)
      ! the face of the H cell on the side of fH (odd: lower index), its outward normal
      nrm = 0.d0
      if (mod(fH, 2) == 1) then
        X = merge(rlo(d), rhi(d), sH(d) > 0.d0)
        nrm(d) = -sH(d)
      else
        X = merge(rhi(d), rlo(d), sH(d) > 0.d0)
        nrm(d) = sH(d)
      endif
      call node_box(blk(1), gc(1), gc(2), gc(3), clo, chi)
      olo = max(rlo, clo)
      ohi = min(rhi, chi)
      ae = max(0.d0, ohi(a1) - olo(a1))*max(0.d0, ohi(a2) - olo(a2))
      xe = 0.5d0*(olo + ohi)
      xe(d) = X
      dpv = max(dpv, norm(res%ps(:,q) - ae*nrm)/hH**2)
      dpx = max(dpx, norm(res%px(:,q) - xe)/h)
      pe(:,gc(1),gc(2),gc(3)) = pe(:,gc(1),gc(2),gc(3)) + ae*nrm
      np(gc(1),gc(2),gc(3)) = np(gc(1),gc(2),gc(3)) + 1
    enddo
    dps = 0.d0
    do k = 1, res%nG(3); do j = 1, res%nG(2); do i = 1, res%nG(1)
      if (np(i,j,k) > 0) dps = max(dps, norm(res%psum(:,i,j,k) - pe(:,i,j,k))/hH**2)
    enddo; enddo; enddo
    write(*,'(A,7(A,ES9.2))') '  '//trim(tag)//': positions', ' cells ', dpos, ' h, open volumes ', dvo, &
      ' V, faces ', dfv, ' h^2 ', dfx, ' h, pieces ', dpv, ' h^2 ', dpx, ' h, piece sums ', dps
    call check(nbadc == 0, trim(tag)//': a cell retired that H does not hold, or held and not retired')
    call check(dvo <= 2.3d-13, trim(tag)//': open volumes of the cut cells against the box minus H')
    call check(dpos <= 1.2d-11, trim(tag)//': cell positions against the centroids of the box minus H')
    call check(dfv <= 2.2d-13 .and. dfx <= 1.2d-11, trim(tag)//': open face vectors or centroids')
    call check(dpv <= 4.d-13 .and. dpx <= 1.2d-11, trim(tag)//': piece vectors or centroids')
    call check(dps <= 4.d-13, trim(tag)//': piece sums of the cells')
  end subroutine box_positions

  ! ------------------------------------------------------------------------------------------- tied partners

  ! G = [0, 2]^3 of 8^3 cells; H = [0.55, 1.5]^2 x [0.5, 1.5] (5^3 cells), every face cut. The cells (3, 3, k),
  ! k = 3..6, along H's edge x = y = 0.55 keep the open fraction 0.36 (an L-shaped open part, symmetric about
  ! x = y); their neighbours i- and j- are untouched and score exactly alike (k- scores below, the others are small):
  ! the fixed order i-, i+, j-, j+, k-, k+ gives the partner i-, (2, 3, k)
  subroutine tied_partners()
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    real(8) :: snap
    integer :: k, g, nok
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    call make_block(blk(1), [8, 8, 8], box_map([0.d0, 0.d0, 0.d0], [2.d0, 2.d0, 2.d0]))
    call make_block(blk(2), [5, 5, 5], box_map([0.55d0, 0.55d0, 0.5d0], [0.95d0, 0.95d0, 1.d0]))
    call masks(blk(2)%dim, [.true., .true., .true., .true., .true., .true.], m105)
    call masks(blk(1)%dim, [.false., .false., .false., .false., .false., .false.], m106)
    snap = 1.d-12*min(min_size(blk(1)), min_size(blk(2)))
    call cut_pair(blk, 2, 1, m105, m106, snap, res)
    call check(res%ierr == 0, 'tied partners: cut_pair stopped: '//trim(res%msg))
    if (res%ierr /= 0) return
    nok = 0
    do k = 3, 6
      g = res%grp(3, 3, k)
      if (g == 0) cycle
      if (all(res%gsmall(:,g) == [3, 3, k]) .and. all(res%gpart(:,g) == [2, 3, k])) nok = nok + 1
    enddo
    write(*,'(A,I0,A)') '  tied partners: ', nok, ' of the 4 corner cells merged with their i- neighbour'
    call check(nok == 4, 'tied partners: a corner cell not merged with its i- neighbour (the first of a tie)')
  end subroutine tied_partners

  ! --------------------------------------------------------------------------- inverse at large coordinates

  ! A uniform block of cells 0.1 at (1000, 1000, 1000): the round-off of the trilinear map is about 1e-12 of a cell,
  ! so a Newton step never falls below 1e-14 there; the inverse must still converge (a step that no longer halves)
  ! and reproduce each target
  subroutine inverse_at_large_coordinates()
    type(block_type) :: b
    real(8), parameter :: o(3) = [1000.d0, 1000.d0, 1000.d0]
    real(8) :: P(3,5), x(3), w(8), err
    integer :: t, m, n, d(3,8), ndrop, ierr, nbad
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    call make_block(b, [4, 4, 4], box_map(o, [0.4d0, 0.4d0, 0.4d0]))
    P(:,1) = o + [0.137d0, 0.211d0, 0.263d0]
    P(:,2) = o + [0.2718d0, 0.1414d0, 0.1732d0]
    P(:,3) = o + [0.0913d0, 0.3071d0, 0.2236d0]
    P(:,4) = o + [0.3162d0, 0.2449d0, 0.0707d0]
    P(:,5) = o + [0.1999d0, 0.1001d0, 0.3333d0]
    nbad = 0
    err = 0.d0
    do t = 1, 5
      call donor_weights(b, P(:,t), DONOR_PLAIN, min(4, max(1, int((P(:,t) - o)/0.1d0) + 1)), n, d, w, ndrop, ierr)
      if (ierr /= 0 .or. n < 1) then
        nbad = nbad + 1
        cycle
      endif
      x = 0.d0
      do m = 1, n
        x = x + w(m)*x24(b, d(:,m))
      enddo
      err = max(err, maxval(abs(x - P(:,t)))/0.1d0)
    enddo
    write(*,'(A,I0,A,ES9.2,A)') '  inverse at large coordinates: ', 5 - nbad, ' of 5 targets inverted, largest '// &
      'miss ', err, ' of a cell'
    call check(nbad == 0, 'inverse at large coordinates: a trilinear inverse did not converge')
    ! measured 2.3e-12 of a cell (ifx), x 100
    call check(err <= 2.3d-10, 'inverse at large coordinates: weights do not reproduce the target')
  end subroutine inverse_at_large_coordinates

  ! ------------------------------------------------------------------------------------------ owner of a thin overlap

  ! A = [0, 1]^3 of 4^3 cells (0.25), B = [0.9, 1.9] x [0, 1]^2 of 10^3 cells (0.1): the overlap x in [0.9, 1] holds
  ! the node means of B's first layer of cells and none of A's. B is measured 0.1; A, with no cell inside B, is not
  ! measured, so the finer B owns
  subroutine owner_of_a_thin_overlap()
    type(block_type) :: blk(2)
    real(8) :: hA, hB
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    call make_block(blk(1), [4, 4, 4], box_map([0.d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0]))
    call make_block(blk(2), [10, 10, 10], box_map([0.9d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0]))
    call owner_measure(blk, 1, 2, 1.d-13, hA, hB)
    write(*,'(A,ES12.5,A,ES12.5)') '  owner of a thin overlap: h of A ', hA, ', of B ', hB
    call check(abs(hB - 0.1d0) <= 1.d-15, 'owner of a thin overlap: B not measured 0.1')
    call check(hA > hB, 'owner of a thin overlap: A, with no cell inside B, measured below B')
  end subroutine owner_of_a_thin_overlap

  ! ----------------------------------------------------------------------------------- flat and inverted cells

  ! The box pair with G's node plane i = 4 (x = 1) moved to x = 0.75 (onto plane 3: the cells i = 4 are flat) or to
  ! x = 1.3 (beyond plane 5: the cells i = 5 are inverted): the pair is refused, naming the first such cell
  subroutine flat_and_inverted_cells()
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    integer :: leg
    real(8) :: x(2) = [0.75d0, 1.3d0]
    character(len=8) :: what(2) = ['flat    ', 'inverted']
    character(len=12) :: cell(2) = ['(4, 1, 1)   ', '(5, 1, 1)   ']
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    do leg = 1, 2
      warp_i = 4
      warp_x = x(leg)
      call make_block(blk(1), [8, 8, 8], box_map([0.d0, 0.d0, 0.d0], [2.d0, 2.d0, 2.d0]))
      warp_i = -1
      call make_block(blk(2), [5, 5, 5], box_map([0.5625d0, 0.59375d0, 0.53125d0], [0.9375d0, 0.9375d0, 0.9375d0]))
      call masks(blk(2)%dim, [.true., .true., .true., .true., .true., .true.], m105)
      call masks(blk(1)%dim, [.false., .false., .false., .false., .false., .false.], m106)
      call cut_pair(blk, 2, 1, m105, m106, 1.d-13, res)
      write(*,'(A,A,A,I0,A,A)') '  ', trim(what(leg)), ' cell: code ', res%ierr, ': ', trim(res%msg)
      call check(res%ierr == 11 .and. index(res%msg, 'block 1 cell '//trim(cell(leg))//': signed volume') > 0 .and. &
        index(res%msg, 'a flat or inverted cell cannot be cut') > 0, trim(what(leg))//' cell: not refused')
    enddo
  end subroutine flat_and_inverted_cells

  ! ------------------------------------------------------------------------------------- owner by the node mean

  ! A = one cell, [0, 1]^3 with its face x = 1 shrunk to [0.45, 0.55]^2: node mean x = 0.5, 24-tetrahedron centroid
  ! x = 0.277; B = [0.4, 1.4] x [-1, 2]^2 (4^3 cells) holds the node mean and not the centroid: A is measured, by its
  ! one cell
  subroutine owner_by_node_mean()
    type(block_type) :: blk(2)
    real(8) :: hA, hB
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    taper_i = 1
    taper_f = 0.1d0
    call make_block(blk(1), [1, 1, 1], box_map([0.d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0]))
    taper_i = -1
    call make_block(blk(2), [4, 4, 4], box_map([0.4d0, -1.d0, -1.d0], [1.d0, 3.d0, 3.d0]))
    call owner_measure(blk, 1, 2, 1.d-13, hA, hB)
    write(*,'(A,ES12.5,A,ES12.5,A,ES12.5)') '  owner by the node mean: h of A ', hA, ' (its cell ', &
      blk(1)%vol(1,1,1)**(1.d0/3.d0), '), centroid x ', x24(blk(1), [1, 1, 1])
    call check(abs(hA - blk(1)%vol(1,1,1)**(1.d0/3.d0)) <= 1.d-15, &
      'owner by the node mean: the cell whose node mean lies in B not measured')
  end subroutine owner_by_node_mean

  ! ------------------------------------------------------------------------------------------ stops of the module

  ! An input for every stop of cut_pair an input can reach, its message compared whole; the 105 masks hold only facelets
  ! that reach into G, as the driver's do. 1: the box pair with H's i- face left out of the 105 mask (the cut cells
  ! along it do not close); 2: a slab of H one cell thick inside the first cells of G, its i- face left out (the cone of
  ! the missing piece turns the covered volume negative); 4: one cell of G cut to 0.3, no neighbour; 5: H's 105 face
  ! 0.15 from G's boundary, its second ghost layer outside G; 6: G's 106 face reaching 0.2 beyond H; 7: H ending 0.1
  ! beyond G's 106 face, less than two cells of G; 13: G = [0, 2] x [0, 1]^2, H = [0.5, 1.5] x [0.3, 1.65] x [0, 1], its
  ! i faces 105 up to y = 1.05, the last row across G's boundary (y = 1), G's face j+ 106 inside H; 11 and 12:
  ! flat_and_inverted_cells, cells_too_small. The other stops check the code itself: a cut that closes cell by cell with
  ! its covered volumes within bounds also balances (3); a retired cell lies inside H, whose donor lattice reaches
  ! beyond it (8); a face between a clipped cell and a cell off the shell meets no boundary of H (9); the trilinear
  ! inverse (10) is checked on its own (inverse_at_large_coordinates)
  subroutine stops_of_the_module()
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    logical, parameter :: F = .false., T = .true.
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    call make_block(blk(1), [8, 8, 8], box_map([0.d0, 0.d0, 0.d0], [2.d0, 2.d0, 2.d0]))
    call make_block(blk(2), [5, 5, 5], box_map([0.5625d0, 0.59375d0, 0.53125d0], [0.9375d0, 0.9375d0, 0.9375d0]))
    call masks(blk(2)%dim, [F, T, T, T, T, T], m105)
    call masks(blk(1)%dim, [F, F, F, F, F, F], m106)
    call stop_leg(blk, m105, m106, 1, '[ERROR] chimera-cut: block 1 cell (3, 3, 3): its open faces and pieces do '// &
      'not close, |defect| =  5.47E-01 h^2 (limit 1e-11 h^2)')
    call make_block(blk(1), [4, 4, 4], box_map([0.d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0]))
    call make_block(blk(2), [1, 4, 4], box_map([0.025d0, -0.5d0, -0.5d0], [0.025d0, 2.d0, 2.d0]))
    call masks(blk(2)%dim, [F, T, F, F, F, F], m105)
    m105(2)%m = F
    m105(2)%m(2:3, 2:3) = T
    call masks(blk(1)%dim, [F, F, F, F, F, F], m106)
    call stop_leg(blk, m105, m106, 2, '[ERROR] chimera-cut: block 1 cell (1, 1, 1): covered volume -5.21E-04 of a '// &
      'cell of volume  1.56E-02')
    call make_block(blk(1), [1, 1, 1], box_map([0.d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0]))
    call make_block(blk(2), [3, 4, 4], box_map([0.3d0, -0.5d0, -0.5d0], [1.d0, 2.d0, 2.d0]))
    call masks(blk(2)%dim, [T, F, F, F, F, F], m105)
    m105(1)%m = F
    m105(1)%m(2:3, 2:3) = T
    call masks(blk(1)%dim, [F, F, F, F, F, F], m106)
    call stop_leg(blk, m105, m106, 4, '[ERROR] chimera-cut: block 1 cell (1, 1, 1): open fraction 0.3000, below '// &
      '0.5 - 1e-12, and no face neighbour of open fraction 0.5 - 1e-12 or more is free to merge with')
    call make_block(blk(1), [4, 4, 4], box_map([0.d0, 0.d0, 0.d0], [1.d0, 1.d0, 1.d0]))
    call make_block(blk(2), [10, 5, 5], box_map([0.15d0, 0.d0, 0.d0], [2.d0, 1.d0, 1.d0]))
    call masks(blk(2)%dim, [T, F, F, F, F, F], m105)
    call masks(blk(1)%dim, [F, T, F, F, F, F], m106)
    call stop_leg(blk, m105, m106, 5, '[ERROR] chimera-cut: block 2 face 1: 25 ghost cells have no non-retired '// &
      'donor in block 1 (the overlap is narrower than two cells of block 2 beyond the cut)')
    call make_block(blk(2), [7, 4, 5], box_map([0.6d0, 0.d0, 0.d0], [1.4d0, 0.8d0, 1.d0]))
    call masks(blk(2)%dim, [T, F, F, T, F, F], m105)
    m105(4)%m(3:, :) = F
    call stop_leg(blk, m105, m106, 6, '[ERROR] chimera-cut: block 1 face 2: 4 facelets declared chimera-cut lie '// &
      'partly outside block 2: only a face inside the owner can be cut')
    call make_block(blk(2), [5, 5, 5], box_map([0.6d0, 0.d0, 0.d0], [0.5d0, 1.d0, 1.d0]))
    call masks(blk(2)%dim, [T, F, F, F, F, F], m105)
    call stop_leg(blk, m105, m106, 7, '[ERROR] chimera-cut: block 1 face 2: 16 ghost cells have no donor in block '// &
      '2 (block 2 extends less than two cells of block 1 beyond the face)')
    call make_block(blk(1), [8, 4, 4], box_map([0.d0, 0.d0, 0.d0], [2.d0, 1.d0, 1.d0]))
    call make_block(blk(2), [5, 9, 5], box_map([0.5d0, 0.3d0, 0.d0], [1.d0, 1.35d0, 1.d0]))
    call masks(blk(2)%dim, [T, T, T, F, F, F], m105)
    m105(1)%m(6:, :) = F
    m105(2)%m(6:, :) = F
    call masks(blk(1)%dim, [F, F, F, T, F, F], m106)
    m106(4)%m = F
    m106(4)%m(3:6, :) = T
    call stop_leg(blk, m105, m106, 13, '[ERROR] chimera-cut: block 2 face 1: 5 facelets declared chimera-cut lie '// &
      'partly outside block 1: a face of the owner must lie inside the block it cuts')
  end subroutine stops_of_the_module

  ! One stop: G = blk(1) cut by H = blk(2) must stop with this code and this message
  subroutine stop_leg(blk, m105, m106, code, want)
    type(block_type), intent(in) :: blk(2)
    type(cut_face_mask_t), intent(in) :: m105(6), m106(6)
    integer, intent(in) :: code
    character(len=*), intent(in) :: want
    type(cut_result_t) :: res
    character(len=20) :: tag
    call cut_pair(blk, 2, 1, m105, m106, 1.d-13, res)
    write(tag,'(A,I0)') 'stop ', code
    write(*,'(A,A,I0,A,A)') '  '//trim(tag), ': code ', res%ierr, ': ', trim(res%msg)
    call check(res%ierr == code .and. trim(res%msg) == want, trim(tag)//': another stop, or another message')
  end subroutine stop_leg

  ! ------------------------------------------------------------------------------------ frame of a tapered block

  ! G = [0, 2]^2 x [0, 1] of 2 x 2 x 1 cells, its node plane i = 0 shrunk in y about 1.5 by 0.5 (a right-handed block
  ! whose ghost nodes at i = -2 are turned over); H = [1.2, 2]^2 x [0, 1] cuts the cell (2, 2, 1) to 0.36. G is cut
  ! as a right-handed block: no cell refused, the open volume 0.36 and the pieces' normal (-0.8, -0.8, 0)
  subroutine frame_of_a_tapered_block()
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    call tapered_pair(blk, m105, m106)
    call cut_pair(blk, 2, 1, m105, m106, 1.d-13, res)
    write(*,'(A,I0,A,ES23.16,A,3F8.4)') '  frame of a tapered block: code ', res%ierr, ', open volume of (2, 2, 1) ', &
      merge(res%vopen(2,2,1), -1.d0, res%ierr == 0), ', piece normal', merge(res%psum(:,2,2,1), [0.d0, 0.d0, 0.d0], &
      res%ierr == 0)
    call check(res%ierr == 0, 'frame of a tapered block: cut_pair stopped: '//trim(res%msg))
    if (res%ierr /= 0) return
    call check(abs(res%vopen(2,2,1) - 0.36d0) <= 2.3d-13 .and. norm(res%psum(:,2,2,1) - [-0.8d0, -0.8d0, 0.d0]) <= &
      1.d-13, 'frame of a tapered block: open volume or piece normal of (2, 2, 1)')
  end subroutine frame_of_a_tapered_block

  ! The tapered pair: G = [0, 2]^2 x [0, 1] (2 x 2 x 1 cells) with the node plane i = 0 shrunk in y about 1.5 by 0.5,
  ! H = [1.2, 2]^2 x [0, 1] (4 x 4 x 1 cells), its faces i- and j- on the cut
  subroutine tapered_pair(blk, m105, m106)
    type(block_type), intent(out) :: blk(2)
    type(cut_face_mask_t), intent(out) :: m105(6), m106(6)
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    taper_i = 0
    taper_f = [0.5d0, 1.d0]
    taper_c = [1.5d0, 0.5d0]
    call make_block(blk(1), [2, 2, 1], box_map([0.d0, 0.d0, 0.d0], [2.d0, 2.d0, 1.d0]))
    taper_i = -1
    taper_f = 1.d0
    taper_c = 0.5d0
    call make_block(blk(2), [4, 4, 1], box_map([1.2d0, 1.2d0, 0.d0], [0.8d0, 0.8d0, 1.d0]))
    call masks(blk(2)%dim, [.true., .false., .true., .false., .false., .false.], m105)
    call masks(blk(1)%dim, [.false., .false., .false., .false., .false., .false.], m106)
  end subroutine tapered_pair

  ! ------------------------------------------------------------------------------- partners by their positions

  ! A partner is scored by its 24-tetrahedron centroid when untouched and by its open centroid when cut.
  ! 1. G = [0, 2]^2 x [0, 1] of 2 x 2 x 1 cells, its node plane i = 0 shrunk in y about 1.5 by 0.5: the cells (1, j)
  !    keep their node mean, their centroid moves to x = 0.556; H = [1.2, 2]^2 x [0, 1] cuts (2, 2) to 0.36, with
  !    the piece normal (-1, -1, 0): by node means its neighbours i- and j- score alike, by centroids j- leads.
  ! 2. G = [0, 3] x [0, 2] x [0, 1] of 3 x 2 x 1 cells, H = [0.55, 2.7] x [0.4, 2] x [0, 1]: (2, 1) is cut to 0.4 with
  !    the piece normal (0, -1, 0), its neighbours i- and i+ are cut to 0.73 and 0.58 and score alike by their
  !    centroids (the first, i-, is taken), while their open centroids lie at y = 0.426 and 0.355; (3, 2), cut to
  !    0.3, then takes (3, 1).
  subroutine partners_by_position()
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    integer :: g, nok
    call tapered_pair(blk, m105, m106)
    call cut_pair(blk, 2, 1, m105, m106, 1.d-13, res)
    call check(res%ierr == 0, 'partners by position, 1: cut_pair stopped: '//trim(res%msg))
    if (res%ierr == 0) then
      write(*,'(A,I0,A,3I2,A,3I2)') '  partners by position, 1: groups ', res%ngroup, ', ', res%gsmall(:,1), ' ->', &
        res%gpart(:,1)
      call check(res%ngroup == 1 .and. all(res%gsmall(:,1) == [2, 2, 1]) .and. all(res%gpart(:,1) == [2, 1, 1]), &
        'partners by position, 1: (2, 2, 1) not merged with (2, 1, 1), its neighbour by centroids')
    endif
    call make_block(blk(1), [3, 2, 1], box_map([0.d0, 0.d0, 0.d0], [3.d0, 2.d0, 1.d0]))
    call make_block(blk(2), [20, 16, 1], box_map([0.55d0, 0.4d0, 0.d0], [2.15d0, 1.6d0, 1.d0]))
    call masks(blk(2)%dim, [.true., .true., .true., .false., .false., .false.], m105)
    call masks(blk(1)%dim, [.false., .false., .false., .false., .false., .false.], m106)
    call cut_pair(blk, 2, 1, m105, m106, 1.d-13, res)
    call check(res%ierr == 0, 'partners by position, 2: cut_pair stopped: '//trim(res%msg))
    if (res%ierr == 0) then
      nok = 0
      do g = 1, res%ngroup
        if (all(res%gsmall(:,g) == [2, 1, 1]) .and. all(res%gpart(:,g) == [1, 1, 1])) nok = nok + 1
        if (all(res%gsmall(:,g) == [3, 2, 1]) .and. all(res%gpart(:,g) == [3, 1, 1])) nok = nok + 1
      enddo
      write(*,'(A,I0,A,I0)') '  partners by position, 2: groups ', res%ngroup, ', as expected ', nok
      call check(res%ngroup == 2 .and. nok == 2, 'partners by position, 2: not (2, 1, 1) -> (1, 1, 1) and ' // &
        '(3, 2, 1) -> (3, 1, 1)')
    endif
  end subroutine partners_by_position

  ! ------------------------------------------------------------------------------- cells too small for coordinates

  ! The box pair translated by 1e8: its smallest cell (0.1875) 5.3e8 times below its coordinates, ru = 7.6e6 above
  ! 1e6: refused with both blocks named
  subroutine cells_too_small()
    type(block_type) :: blk(2)
    type(cut_face_mask_t) :: m105(6), m106(6)
    type(cut_result_t) :: res
    real(8) :: hG, hH, xG, xH
    mesh_cfg%meshType = 3
    mesh_cfg%gc = [2, 2, 2]
    mesh_cfg%delthe = 0.d0
    shift = 1.d8
    call make_block(blk(1), [8, 8, 8], box_map([0.d0, 0.d0, 0.d0], [2.d0, 2.d0, 2.d0]))
    call make_block(blk(2), [5, 5, 5], box_map([0.5625d0, 0.59375d0, 0.53125d0], [0.9375d0, 0.9375d0, 0.9375d0]))
    shift = 0.d0
    call masks(blk(2)%dim, [.true., .true., .true., .true., .true., .true.], m105)
    call masks(blk(1)%dim, [.false., .false., .false., .false., .false., .false.], m106)
    call block_scales(blk(1), hG, xG)
    call block_scales(blk(2), hH, xH)
    call cut_pair(blk, 2, 1, m105, m106, pair_snap(hG, hH, xG, xH), res)
    write(*,'(A,I0,A,ES9.2,A,A)') '  cells too small for their coordinates: code ', res%ierr, ', ru ', res%ru, ': ', &
      trim(res%msg)
    call check(res%ierr == 12 .and. index(res%msg, 'blocks 2 and 1: the smallest cell') > 0 .and. &
      index(res%msg, 'too small for their coordinates in double precision') > 0, &
      'cells too small for their coordinates: not refused, or the blocks not named')
  end subroutine cells_too_small

end program cut_geometry_check
